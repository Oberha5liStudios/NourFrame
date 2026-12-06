import { randomBytes } from 'node:crypto';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';

export const plannerScopes = ['plans:read', 'plans:write'];
export const chatgptClient = 'https://chatgpt.com/oauth/client.json';
export const chatgptCallback = 'https://chatgpt.com/connector_platform_oauth_redirect';

const clientDocument = z.object({
  client_id: z.literal(chatgptClient),
  redirect_uris: z.array(z.string()).refine(uris => uris.includes(chatgptCallback)),
  token_endpoint_auth_methods_supported: z.array(z.string()).refine(methods => methods.includes('none')),
  response_types: z.array(z.string()).refine(types => types.includes('code')),
  grant_types: z.array(z.string()).refine(grants => grants.includes('authorization_code')),
});

export async function verifyChatgptClient() {
  const response = await fetch(chatgptClient, { redirect: 'error', signal: AbortSignal.timeout(10_000) });
  if (!response.ok || !clientDocument.safeParse(await response.json()).success) {
    throw Error('ChatGPT client metadata could not be verified');
  }
}

const caller = z.object({
  client_id: z.literal(chatgptClient), redirect_uri: z.literal(chatgptCallback),
  state: z.string().min(1).max(1024),
});
const authorize = caller.extend({
  response_type: z.literal('code'),
  code_challenge_method: z.literal('S256'), code_challenge: z.string().regex(/^[A-Za-z0-9_-]{43}$/),
  scope: z.string().max(128).refine(s => s.split(' ').every(scope => plannerScopes.includes(scope)))
    .default(plannerScopes.join(' ')),
  resource: z.string().optional(),
  response_mode: z.literal('query').optional(),
});

// The tunnel is the OAuth issuer visible to ChatGPT. Keycloak still authenticates the
// account and signs the access token for the trial resource.
export function registerTrialDiscovery(app: FastifyInstance, client: string, resource: string, keycloak: string) {
  const origin = new URL(resource).origin;
  const pending = new Map<string, { state: string; expires: number }>();
  app.get('/.well-known/oauth-authorization-server', async () => ({
    issuer: origin, authorization_endpoint: origin + '/oauth/authorize', token_endpoint: origin + '/oauth/token',
    client_id_metadata_document_supported: true, authorization_response_iss_parameter_supported: true,
    token_endpoint_auth_methods_supported: ['none'], code_challenge_methods_supported: ['S256'],
    grant_types_supported: ['authorization_code'], response_types_supported: ['code'], scopes_supported: plannerScopes,
  }));
  app.get('/oauth/authorize', async (req, reply) => {
    reply.header('Cache-Control', 'no-store').header('Referrer-Policy', 'no-referrer');
    const knownCaller = caller.safeParse(req.query);
    if (!knownCaller.success) return reply.code(400).send({ error: 'invalid_request' });
    const parsed = authorize.safeParse(req.query);
    if (!parsed.success || (parsed.data.resource !== undefined && parsed.data.resource !== resource)) {
      return reply.redirect(callbackLocation(origin, knownCaller.data.state, 'error', 'invalid_request'));
    }
    const now = Date.now();
    for (const [id, entry] of pending) if (entry.expires <= now) pending.delete(id);
    if (pending.size >= 128) return reply.redirect(callbackLocation(origin, parsed.data.state, 'error', 'temporarily_unavailable'));
    const id = randomBytes(32).toString('base64url');
    pending.set(id, { state: parsed.data.state, expires: now + 10 * 60_000 });
    const location = new URL(keycloak + '/protocol/openid-connect/auth');
    location.search = new URLSearchParams({
      client_id: client, redirect_uri: origin + '/oauth/callback', response_type: 'code', state: id,
      code_challenge_method: 'S256', code_challenge: parsed.data.code_challenge, scope: parsed.data.scope, resource,
    }).toString();
    return reply.redirect(location.href);
  });
  app.get('/oauth/callback', async (req, reply) => {
    reply.header('Cache-Control', 'no-store').header('Referrer-Policy', 'no-referrer');
    const params = z.object({ state: z.string(), iss: z.literal(keycloak),
      code: z.string().min(1).max(2048).optional(), error: z.string().regex(/^[a-z_]{1,64}$/).optional(),
    }).safeParse(req.query);
    if (!params.success) return reply.code(400).send({ error: 'invalid_request' });
    const { state, code, error } = params.data;
    const flow = pending.get(state);
    if (!flow || Date.now() >= flow.expires || Boolean(code) === Boolean(error)) {
      return reply.code(400).send({ error: 'invalid_request' });
    }
    pending.delete(state);
    return reply.redirect(code ? callbackLocation(origin, flow.state, 'code', code)
      : callbackLocation(origin, flow.state, 'error', error!));
  });
}

function callbackLocation(issuer: string, state: string, field: 'code' | 'error', value: string) {
  const location = new URL(chatgptCallback);
  location.search = new URLSearchParams({ iss: issuer, state, [field]: value }).toString();
  return location.href;
}
