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

test('discovery binds both OAuth issuers, client, callback, state and PKCE to this trial', async t => {
  const app = Fastify();
  t.after(() => app.close());
  const resource = 'https://planner.example.test/mcp';
  const origin = new URL(resource).origin;
  const keycloak = 'https://identity.example.test/realms/test';
  const client = 'https://chatgpt.com/oauth/client.json';
  const callback = 'https://chatgpt.com/connector_platform_oauth_redirect';
  registerTrialExchange(app, 'fixture', resource, keycloak, Date.now() + 60_000, true);
  const metadata = (await app.inject('/.well-known/oauth-authorization-server')).json();
  assert.equal(metadata.issuer, origin);
  assert.equal(metadata.client_id_metadata_document_supported, true);
  assert.equal(metadata.authorization_response_iss_parameter_supported, true);
  assert.deepEqual(metadata.token_endpoint_auth_methods_supported, ['none']);
  const authorization = { client_id: client, redirect_uri: callback, state: 'first-chat',
    code_challenge_method: 'S256', code_challenge: 'a'.repeat(43), response_type: 'code', resource };
  const start = (fields = {}) => app.inject('/oauth/authorize?' + new URLSearchParams({ ...authorization, ...fields }));
  for (const fields of [{ client_id: 'https://example.test/client.json' }, { redirect_uri: 'https://example.test/' }]) {
    assert.equal((await start(fields)).statusCode, 400);
  }
  for (const fields of [{ resource: 'https://other.test/mcp' }, { code_challenge_method: 'plain' }, { scope: 'health:read' }]) {
    const response = await start(fields);
    const location = new URL(response.headers.location);
    assert.equal(location.searchParams.get('iss'), origin);
    assert.equal(location.searchParams.get('error'), 'invalid_request');
  }
  for (const [field, value] of [['error', 'access_denied'], ['code', 'fixture-code']]) {
    const upstream = new URL((await start()).headers.location);
    assert.equal(upstream.origin + upstream.pathname, keycloak + '/protocol/openid-connect/auth');
    assert.equal(upstream.searchParams.get('redirect_uri'), origin + '/oauth/callback');
    assert.equal(upstream.searchParams.get('client_id'), 'fixture');
    assert.equal(upstream.searchParams.get('code_challenge'), authorization.code_challenge);
    assert.equal(upstream.searchParams.get('resource'), resource);
    const state = upstream.searchParams.get('state');
    assert.notEqual(state, authorization.state);
    const back = (overrides = {}) => app.inject('/oauth/callback?' + new URLSearchParams({ state, iss: keycloak, [field]: value, ...overrides }));
    assert.equal((await back({ iss: origin })).statusCode, 400);
    assert.equal((await back({ state: 'different-session' })).statusCode, 400);
    const complete = new URL((await back()).headers.location);
    assert.equal(complete.origin + complete.pathname, callback);
    assert.equal(complete.searchParams.get('state'), authorization.state);
    assert.equal(complete.searchParams.get('iss'), metadata.issuer);
    assert.equal(complete.searchParams.get(field), value);
    assert.equal((await back()).statusCode, 400);
  }
});
