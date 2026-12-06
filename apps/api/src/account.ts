import { Readable } from 'node:stream';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { AccountService, requireMobile } from '@healthos/database';
import type { AccessTokenVerifier, Environment } from '@healthos/configuration';
import type { ProgressFiles } from './progress-files.js';

export function registerAccount(
  app: FastifyInstance,
  accounts: AccountService,
  verify: AccessTokenVerifier,
  env: Environment,
  files?: ProgressFiles,
) {
  app.get('/ready', async () => accounts.ready());
  app.get('/v1/account/sync-versions', async r =>
    accounts.syncVersions(await verify.verify(r.headers.authorization, r.id, ['health:read', 'plans:read'])));
  app.get('/v1/account', async (r) => {
    const ctx = await verify.verify(r.headers.authorization, r.id, ['health:read']);
    requireMobile(ctx);
    return { ...(await accounts.status(ctx.subject)), auditRetentionDays: env.AUDIT_RETENTION_DAYS };
  });
  app.put('/v1/account/assistant', async (r) => {
    const ctx = await verify.verify(r.headers.authorization, r.id, ['health:write']);
    return accounts.setAssistant(ctx, z.strictObject({ enabled: z.boolean() }).parse(r.body).enabled);
  });
  app.get(
    '/v1/account/export',
    { config: { rateLimit: { max: 3, timeWindow: '1 minute' } } },
    async (r, reply) => {
      const ctx = await verify.verify(r.headers.authorization, r.id, ['health:read']);
      requireMobile(ctx);
      const data = accounts.export(ctx, async (a) => {
        if (!files) throw Error('File storage unavailable');
        return files.get(ctx, a);
      });
      return reply
        .type('application/x-ndjson')
        .header('Content-Disposition', 'attachment; filename="NourFrame-server.ndjson"')
        .send(Readable.from(data));
    },
  );
  app.delete('/v1/account', async (r, reply) => {
    const ctx = await verify.verify(r.headers.authorization, r.id, ['health:write']);
    z.strictObject({ confirmation: z.literal('DELETE') }).parse(r.body);
    return reply.code(202).send(await accounts.erase(ctx));
  });
  const email = env.PRIVACY_CONTACT_EMAIL;
  const contact = email
    ? '<p>Contact the NourFrame operator at <a href="mailto:' +
      encodeURIComponent(email) +
      '?subject=NourFrame%20account%20request">' +
      email.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;') +
      '</a>. Include your account email. Never send a password or health records.</p>'
    : '<p>Contact the administrator who supplied your NourFrame sign-in.</p>';
  function page(title: string, body: string) {
    return (
      '<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light"><title>' +
      title +
      ' | NourFrame</title><main><h1>' +
      title +
      '</h1>' +
      body +
      contact +
      '</main></html>'
    );
  }
  app.get('/account-deletion', async (_, reply) =>
    reply
      .type('text/html')
      .send(
        page(
          'Delete your NourFrame account',
          '<p>Open your profile in NourFrame, choose Account &amp; privacy, and select Delete account. You can also request deletion by contacting the operator below, including if you no longer have the app. The operator will verify your identity.</p><p>Deletion removes active nutrition, routines, routes, health records, files and integration credentials from this service. Encrypted backup copies expire under the operator’s retention policy. Other offline devices clear their account copy on reconnect. A pseudonymous closure marker prevents stale clients from recreating the account.</p>',
        ),
      ),
  );
  app.get('/privacy', async (_, reply) =>
    reply
      .type('text/html')
      .send(
        page(
          'NourFrame privacy',
          '<p>NourFrame stores your food diary, plans, activity and progress on your device and syncs account records to your operator’s server. Device health imports and exact GPS routes have separate backup controls. Optional map requests disclose the displayed area to your map provider. Optional food lookups send search terms or barcodes to the selected provider. Hevy uses the connection you authorize. If push is enabled, Apple or Google processes the delivery token.</p><p>In Account &amp; privacy you can export records, control assistant access, or <a href="/account-deletion">request deletion</a>. You can disconnect integrations in Health and revoke device permissions in system settings.</p><p>Audit events expire after ' +
            env.AUDIT_RETENTION_DAYS +
            ' days. The default local encrypted backup retention is 30 days. Ask your operator about offsite retention and the identity provider. The app includes no advertising SDK.</p>',
        ),
      ),
  );
}

export async function eraseIdentity(env: Environment, subject: string) {
  if (env.AUTH_DEV_BYPASS && subject === env.AUTH_DEV_USER_SUB) return;
  if (!env.KEYCLOAK_ERASURE_CLIENT_ID || !env.KEYCLOAK_ERASURE_CLIENT_SECRET)
    throw Error('Identity cleanup requires configuration');
  if (!/^[a-z0-9_-]+$/i.test(subject)) throw Error('Invalid identity identifier');
  const issuer = new URL(env.KEYCLOAK_ISSUER);
  const path = issuer.pathname.match(/^(.*)\/realms\/([^/]+)\/?$/);
  if (!path) throw Error('Invalid realm issuer');
  const options = { signal: AbortSignal.timeout(12000), redirect: 'error' as const };
  const token = await fetch(env.KEYCLOAK_ISSUER.replace(/\/$/, '') + '/protocol/openid-connect/token', {
    ...options,
    method: 'POST',
    body: new URLSearchParams({
      grant_type: 'client_credentials',
      client_id: env.KEYCLOAK_ERASURE_CLIENT_ID,
      client_secret: env.KEYCLOAK_ERASURE_CLIENT_SECRET,
    }),
  });
  if (!token.ok) throw Error('Identity cleanup authorization unavailable');
  const { access_token } = (await token.json()) as { access_token?: string };
  if (!access_token) throw Error('Identity cleanup authorization unavailable');
  const res = await fetch(
    issuer.origin + path[1] + '/admin/realms/' + path[2] + '/users/' + encodeURIComponent(subject),
    { ...options, method: 'DELETE', headers: { authorization: 'Bearer ' + access_token } },
  );
  if (!res.ok && res.status !== 404) throw Error('Identity cleanup pending');
}
