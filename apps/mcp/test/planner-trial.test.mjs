import assert from 'node:assert/strict';
import test from 'node:test';
import Fastify from 'fastify';
import { registerTrialExchange, trialTools } from '../dist/planner-trial.js';

test('trial exchanges only its PKCE code at the configured issuer and binds the resource', async t => {
  const issuer = Fastify();
  let calls = 0;
  issuer.addContentTypeParser('application/x-www-form-urlencoded', { parseAs: 'string' }, (_req, body, done) => done(null, body));
  issuer.post('/realms/test/protocol/openid-connect/token', async req => {
    const form = new URLSearchParams(req.body);
    assert.equal(form.get('client_id'), 'fixture');
    assert.equal(form.get('resource'), 'https://example.test/mcp');
    calls++;
    return { access_token: 'synthetic', token_type: 'Bearer' };
  });
  const origin = await issuer.listen({ host: '127.0.0.1', port: 0 });
  const server = Fastify();
  t.after(async () => { await server.close(); await issuer.close(); });
  registerTrialExchange(server, 'fixture', 'https://example.test/mcp', origin + '/realms/test', Date.now() + 60_000);
  const form = new URLSearchParams({ client_id: 'fixture', grant_type: 'authorization_code', code: 'fixture',
    code_verifier: 'a'.repeat(43), redirect_uri: 'https://chatgpt.com/connector/oauth/test' });
  const exchange = f => server.inject({ method: 'POST', url: '/oauth/token',
    headers: { 'content-type': 'application/x-www-form-urlencoded' }, payload: f.toString() });
  const accepted = await exchange(form);
  assert.equal(accepted.statusCode, 200);
  assert.equal(accepted.headers['cache-control'], 'no-store');
  for (const [key, value] of Object.entries({ client_id: 'mobile', grant_type: 'password', resource: 'https://other.test/mcp',
    code_verifier: 'short', redirect_uri: 'https://example.test/callback' })) {
    const invalid = new URLSearchParams(form);
    invalid.set(key, value);
    assert.equal((await exchange(invalid)).statusCode, 400);
  }
  form.append('client_id', 'fixture');
  assert.equal((await exchange(form)).statusCode, 400);
  assert.equal(calls, 1);
  assert.deepEqual([...trialTools].sort(), ['create_weekly_meal_plan','get_daily_meal_plan','get_weekly_meal_plan','publish_meal_plan']);
});

test('expired trials reject requests before parsing credentials or invoking a tool', async t => {
  const server = Fastify();
  t.after(() => server.close());
  registerTrialExchange(server, 'fixture', 'https://example.test/mcp', 'https://issuer.example.test', 0);
  server.post('/mcp', () => { throw Error('should never invoke a tool'); });
  for (const url of ['/mcp', '/oauth/token']) {
    assert.equal((await server.inject({ method: 'POST', url })).statusCode, 410);
  }
});
