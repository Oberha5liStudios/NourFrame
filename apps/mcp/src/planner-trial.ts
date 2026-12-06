import type { FastifyInstance } from 'fastify';
import { z } from 'zod';

import { chatgptCallback, chatgptClient, plannerScopes, registerTrialDiscovery } from './trial-discovery.js';

export const trialTools = new Set(['create_weekly_meal_plan', 'get_weekly_meal_plan', 'get_daily_meal_plan', 'publish_meal_plan']);
export const trialScopes = plannerScopes;
const callback = /^https:\/\/chatgpt\.com\/(connector_platform_oauth_redirect|connector\/oauth\/[A-Za-z0-9_-]+)$/;
const codeGrant = z.object({
  grant_type: z.literal('authorization_code'), client_id: z.string(), code: z.string().min(1),
  code_verifier: z.string().regex(/^[A-Za-z0-9._~-]{43,128}$/), redirect_uri: z.string().regex(callback),
  resource: z.string().optional(),
  scope: z.string().refine(s => s.split(/\s+/).every(v => ['openid', 'profile', ...trialScopes].includes(v))).optional(),
}).strict();

const stages: Record<string, string> = {
  '/mcp': 'mcp', '/oauth/token': 'token', '/oauth/authorize': 'authorize', '/oauth/callback': 'callback',
  '/.well-known/oauth-authorization-server': 'issuer', '/.well-known/oauth-protected-resource': 'resource',
  '/.well-known/oauth-protected-resource/mcp': 'resource',
};

// Only the temporary process registers this route. Password entry stays on Keycloak.
export function registerTrialExchange(app: FastifyInstance, clientId: string, resource: string, issuer: string, expires: number, discovery = false) {
  app.addHook('onRequest', async (_req, reply) => {
    if (Date.now() >= expires) return reply.code(410).send({ error: 'trial_ended' });
  });
  app.addHook('onResponse', async (req, reply) => {
    const path = req.routeOptions.url;
    const stage = path && stages[path];
    if (stage) req.log.info({ trialStage: stage, status: reply.statusCode }, 'Planner trial request');
  });
  if (discovery) registerTrialDiscovery(app, clientId, resource, issuer);
  app.addContentTypeParser('application/x-www-form-urlencoded', { parseAs: 'string' }, (_req, body, done) => done(null, body));
  app.post('/oauth/token', { bodyLimit: 16_384 }, async (req, reply) => {
    reply.header('Cache-Control', 'no-store').header('Pragma', 'no-cache');
    if (req.headers.authorization || typeof req.body !== 'string') return reply.code(400).send({ error: 'invalid_request' });
    const fields = new URLSearchParams(req.body);
    const parsed = codeGrant.safeParse(Object.fromEntries(fields));
    if (!parsed.success || new Set(fields.keys()).size !== fields.size || parsed.data.client_id !== (discovery ? chatgptClient : clientId) ||
        (discovery && (parsed.data.redirect_uri !== chatgptCallback ||
          parsed.data.scope?.split(/\s+/).some(scope => !trialScopes.includes(scope)))) ||
        (parsed.data.resource !== undefined && parsed.data.resource !== resource)) {
      return reply.code(400).send({ error: 'invalid_request' });
    }
    if (discovery) {
      fields.set('client_id', clientId);
      fields.set('redirect_uri', new URL('/oauth/callback', resource).href);
    }
    fields.set('resource', resource);
    try {
      const response = await fetch(issuer + '/protocol/openid-connect/token', {
        method: 'POST', body: fields, redirect: 'error', signal: AbortSignal.timeout(12_000),
      });
      const data = await response.json();
      if (response.ok) return reply.send(data);
      return reply.code(response.status >= 400 ? response.status : 502).send({
        error: ['invalid_grant', 'invalid_client', 'invalid_scope', 'invalid_target'].includes(data?.error) ? data.error : 'invalid_request',
      });
    } catch { return reply.code(502).send({ error: 'temporarily_unavailable' }); }
  });
}
