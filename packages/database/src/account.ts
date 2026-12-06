import { createHash } from 'node:crypto';
import { type UserContext } from '@healthos/domain';
import { attachmentSchema, type Attachment } from '@healthos/contracts';
import type { DB } from './mutation.js';
import { requireMobile } from './activity.js';

export const subjectHash = (subject: string) => createHash('sha256').update(subject).digest('hex');
// Only these fixed identifiers enter export SQL. Credential stores and replay receipts are excluded.
const collections = [
  ['meal_plans', 'user_subject'],
  ['planned_meals', 'user_subject'],
  ['food_logs', 'user_subject'],
  ['library_foods', 'user_subject'],
  ['nutrition_targets', 'user_subject'],
  ['weigh_ins', 'user_subject'],
  ['plan_history', 'user_subject'],
  ['grocery_lists', 'user_subject'],
  ['pantry_inventory', 'user_subject'],
  ['progress_entries', 'user_subject'],
  ['nutrition_target_history', 'user_subject'],
  ['audit_logs', 'user_subject'],
  ['hevy_imports', 'owner'],
  ['platform_mirrors', 'owner'],
  ['wellness_entries', 'owner'],
  ['account_privacy', 'owner'],
] as const;
export class AccountService {
  constructor(private db: DB) {}
  async ready() {
    await this.db.$client`select owner from account_privacy limit 1`;
    return { status: 'ready' };
  }
  async syncVersions(ctx: UserContext) {
    requireMobile(ctx);
    const [versions] = await this.db.$client`select
      coalesce((select mobile_sync_revision::text from users where subject=${ctx.subject}), '0') as nutrition,
      coalesce((select change::text from wellness_entries where owner=${ctx.subject} order by change desc limit 1), '0') as wellness,
      coalesce((select xmin::text from hevy_links where owner=${ctx.subject}), '0') as training`;
    return versions!;
  }
  async status(subject: string) {
    const [r] = await this.db.$client`select
      exists(select from account_erasures where subject_hash=${subjectHash(subject)}) as closed,
      exists(select from account_privacy where owner=${subject} and assistant_access) as assistant`;
    return { closed: Boolean(r!.closed), assistantAccess: Boolean(r!.assistant) };
  }
  async setAssistant(ctx: UserContext, enabled: boolean) {
    requireMobile(ctx);
    await this.db.$client.begin(async (tx) => {
      await tx`insert into users(subject) values(${ctx.subject}) on conflict do nothing`;
      await tx`insert into account_privacy(owner,assistant_access) values(${ctx.subject},${enabled})
        on conflict(owner) do update set assistant_access=excluded.assistant_access`;
      await tx`insert into audit_logs(id,user_subject,request_id,action,entity_type,entity_id,summary)
        values(gen_random_uuid(),${ctx.subject},${ctx.requestId},'privacy.assistant','account','self',${JSON.stringify({ enabled })}::jsonb)`;
    });
    return { assistantAccess: enabled };
  }
  async *export(ctx: UserContext, readFile: (a: Attachment) => Promise<Buffer>) {
    requireMobile(ctx);
    const sql = await this.db.$client.reserve();
    let transactionOpen = false;
    try {
      await sql`begin isolation level repeatable read read only`;
      transactionOpen = true;
      yield JSON.stringify({
        format: 'nourframe-ndjson-v1',
        source: 'server',
        exportedAt: new Date().toISOString(),
      }) + '\n';
      for (const [name, owner] of collections) {
        const strip = name === 'platform_mirrors' ? ['owner', 'device', 'consent'] : [owner];
        const query = sql`select to_jsonb(t) - ${sql.array(strip)}::text[] as data from ${sql(name)} t where ${sql(owner)}=${ctx.subject}`;
        for await (const batch of query.cursor(64)) {
          for (const row of batch) {
            const data = typeof row.data === 'string' ? JSON.parse(row.data) : row.data;
            yield JSON.stringify({ collection: name, data }) + '\n';
            if (name === 'progress_entries' && ['photo', 'report'].includes(data.kind)) {
              const a = attachmentSchema.parse(data.value);
              const bytes = await readFile(a);
              if (createHash('sha256').update(bytes).digest('hex') !== a.sha256)
                throw Error('Attachment unavailable');
              yield JSON.stringify({
                collection: 'attachment_bytes',
                id: a.id,
                mime: a.mime,
                base64: bytes.toString('base64'),
              }) + '\n';
            }
          }
        }
      }
      const [link] = await sql`select share,last_ok from hevy_links where owner=${ctx.subject}`;
      if (link) yield JSON.stringify({ collection: 'hevy_connection', data: link }) + '\n';
      await sql`commit`;
      transactionOpen = false;
      yield '{"complete":true}\n';
    } finally {
      try {
        if (transactionOpen) await sql`rollback`;
      } finally {
        sql.release();
      }
    }
  }
  async erase(ctx: UserContext) {
    requireMobile(ctx);
    const subject = ctx.subject;
    await this.db.$client.begin(async (tx) => {
      await tx`select pg_advisory_xact_lock(hashtextextended(${subject},731))`;
      await tx`select subject from users where subject=${subject} for update`;
      await tx`insert into account_erasures(subject_hash,pending_subject,had_files) values(${subjectHash(subject)},${subject},exists(select from progress_entries where user_subject=${subject} and kind in ('photo','report'))) on conflict do nothing`;
      // Child rows with restrictive foreign keys must precede their parents.
      for (const table of [
        'food_logs',
        'plan_history',
        'planned_meals',
        'meal_plans',
        'push_devices',
        'plan_push_events',
        'grocery_lists',
        'pantry_inventory',
        'progress_entries',
        'nutrition_target_history',
        'nutrition_targets',
        'weigh_ins',
        'library_foods',
        'audit_logs',
        'idempotency_records',
      ]) {
        await tx`delete from ${tx(table)} where user_subject=${subject}`;
      }
      await tx`delete from users where subject=${subject}`;
    });
    return { status: 'accepted' };
  }
  async maintain(days: number, clean: (subject: string, hasFiles: boolean) => Promise<void>) {
    await this.db
      .$client`delete from audit_logs where id in (select id from audit_logs where created_at < now() - make_interval(days=>${days}) order by created_at limit 2000)`;
    for (let i = 0; i < 10; i++) {
      const [r] = await this.db.$client`update account_erasures set retry_after=now()+interval '5 minutes'
        where subject_hash=(select subject_hash from account_erasures where pending_subject is not null and retry_after<=now()
        order by retry_after limit 1 for update skip locked) returning pending_subject,had_files`;
      if (!r) break;
      await this.db.$client.begin(async (tx) => {
        await tx`select pg_advisory_xact_lock(73007)`;
        await clean(r.pending_subject, r.had_files);
      });
      await this.db
        .$client`update account_erasures set pending_subject=null where pending_subject=${r.pending_subject}`;
    }
  }
}
