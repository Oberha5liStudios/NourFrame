import { activityTools, hevyKeySchema, type ActivityTool } from '@healthos/contracts';
import { ActivityService, HevyService, requireMobile } from '@healthos/database';
import type { AccessTokenVerifier } from '@healthos/configuration';
import type { FastifyInstance, FastifyRequest } from 'fastify';
import { z } from 'zod';
export function registerActivity(
  app: FastifyInstance,
  verify: AccessTokenVerifier,
  activity: ActivityService,
  hevy: HevyService,
) {
  const mobile = async (r: FastifyRequest, write = false) => {
    const ctx = await verify.verify(r.headers.authorization, r.id, [write ? 'health:write' : 'health:read']);
    requireMobile(ctx);
    return ctx;
  };
  app.get('/v1/activity/wellness', async (r) =>
    activity.wellnessFeed(
      await mobile(r),
      z.object({ after: z.coerce.number().int().nonnegative().default(0) }).parse(r.query).after,
    ),
  );
  app.get('/v1/activity/wellness/:id', async (r) =>
    activity.wellnessRecord(await mobile(r), z.object({ id: z.uuid() }).parse(r.params).id),
  );
  app.post('/v1/activity/wellness', async (r) => activity.saveWellness(await mobile(r, true), r.body));
  for (const name of Object.keys(activityTools) as ActivityTool[])
    app.post('/v1/activity/' + name, async (r) =>
      activity.read(await verify.verify(r.headers.authorization, r.id, ['health:read']), name, r.body),
    );
  app.get('/v1/activity/hevy', async (r) => hevy.status((await mobile(r)).subject));
  app.get('/v1/activity/hevy/catalog', async (r) => activity.catalog(await mobile(r)));
  app.post('/v1/activity/hevy/connect', async (r) =>
    hevy.connect((await mobile(r, true)).subject, hevyKeySchema.parse(r.body).key),
  );
  app.post('/v1/activity/hevy/authorize', async (r) => hevy.startOAuth((await mobile(r, true)).subject));
  app.get('/v1/activity/hevy/callback', async (r, reply) => {
    const q = z
      .object({ state: z.string().min(32).max(128), code: z.string().min(1).max(2000) })
      .safeParse(r.query);
    reply.header('Cache-Control', 'no-store').header('Referrer-Policy', 'no-referrer').type('text/plain');
    if (!q.success) return reply.code(400).send('Connection was not completed. Return to NourFrame.');
    await hevy.finishOAuth(q.data.state, q.data.code);
    return 'Hevy connected. Return to NourFrame and tap Check connection to see your workouts.';
  });
  app.post('/v1/activity/hevy/sync', async (r) => hevy.sync((await mobile(r, true)).subject));
  app.put('/v1/activity/hevy/sharing', async (r) =>
    hevy.sharing((await mobile(r, true)).subject, z.object({ share: z.boolean() }).parse(r.body).share),
  );
  app.delete('/v1/activity/hevy', async (r) =>
    hevy.disconnect(
      (await mobile(r, true)).subject,
      z.object({ generation: z.uuid().optional() }).parse(r.query).generation,
    ),
  );
  app.get('/v1/activity/backup', async (r) => activity.backup(await mobile(r)));
  app.post('/v1/activity/backup/enable', async (r) => activity.enable(await mobile(r, true), r.body));
  app.put('/v1/activity/backup', async (r) => activity.mirror(await mobile(r, true), r.body));
  app.delete('/v1/activity/backup/:consent', async (r) =>
    activity.removeMirror(await mobile(r, true), z.object({ consent: z.uuid() }).parse(r.params).consent),
  );
}
