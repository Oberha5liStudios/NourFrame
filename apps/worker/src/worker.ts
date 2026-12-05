import { Queue, Worker } from 'bullmq';
import { Redis } from 'ioredis';
import postgres from 'postgres';
import { activePlatforms, deliver } from './transports.js';

if (!process.env.REDIS_URL || !process.env.DATABASE_URL)
  throw new Error('REDIS_URL and DATABASE_URL are required');
const connection = new Redis(process.env.REDIS_URL, { maxRetriesPerRequest: null });
const db = postgres(process.env.DATABASE_URL, { max: 3, prepare: false });
const queue = new Queue('healthos-notifications', { connection });
const platforms = activePlatforms();
console.info({ push: platforms.length ? platforms : 'disabled' }, 'notification transports');
const worker = new Worker(
  queue.name,
  async (job) => {
    if (job.name === 'development-notification') return { delivered: false, reason: 'development transport' };
    if (job.name !== 'plan-updated') throw new Error('Unsupported notification job');
    const { event, installation } = job.data as { event: string; installation: string };
    const [record] = await db`SELECT p.platform,p.token,e.week FROM push_devices p
    JOIN plan_push_events e ON p.user_subject=e.user_subject WHERE e.id=${event}
    AND p.installation=${installation} AND p.enabled AND e.created_at>now()-interval '1 day'`;
    if (!record || !platforms.includes(record.platform)) return { delivered: false };
    const result = await deliver(record.platform, record.token, record.week);
    if (result === 'expired')
      await db`UPDATE push_devices SET enabled=false WHERE installation=${installation} AND token=${record.token}`;
    return { delivered: result === 'sent' };
  },
  { connection, concurrency: 4 },
);
let polling = false;
async function dispatch() {
  if (polling) return;
  polling = true;
  try {
    await db.begin(async (tx) => {
      const events =
        await tx`SELECT id,user_subject FROM plan_push_events WHERE dispatched_at IS NULL ORDER BY created_at LIMIT 50 FOR UPDATE SKIP LOCKED`;
      for (const e of events) {
        const devices = platforms.length
          ? await tx`SELECT installation FROM push_devices WHERE enabled AND user_subject=${e.user_subject} AND platform IN ${tx(platforms)}`
          : [];
        for (const d of devices)
          await queue.add(
            'plan-updated',
            { event: e.id, installation: d.installation },
            {
              jobId: e.id + '-' + d.installation,
              attempts: 8,
              backoff: { type: 'exponential', delay: 5000 },
              removeOnComplete: { age: 604800 },
              removeOnFail: { age: 604800 },
            },
          );
        await tx`UPDATE plan_push_events SET dispatched_at=now() WHERE id=${e.id}`;
      }
      await tx`DELETE FROM plan_push_events WHERE dispatched_at < now()-interval '8 days'`;
    });
  } catch {
    console.error('Notification dispatch temporarily unavailable');
  } finally {
    polling = false;
  }
}
const timer = setInterval(() => void dispatch(), 5000);
void dispatch();
worker.on('failed', (_, err) => console.error({ reason: err.message }, 'notification job failed'));
async function shutdown() {
  clearInterval(timer);
  await worker.close();
  await queue.close();
  await connection.quit();
  await db.end();
}
process.once('SIGINT', () => void shutdown());
process.once('SIGTERM', () => void shutdown());
