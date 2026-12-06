import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createRegistrationServer } from '../chatgpt-registration.mjs';

async function listen(server, t) {
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise(resolve => server.close(resolve)));
  return 'http://127.0.0.1:' + server.address().port;
}

test('ChatGPT registration pins callbacks, limits grants and withholds registration credentials', async t => {
  const dir = await mkdtemp(join(tmpdir(), 'nourframe-registration-'));
  t.after(() => rm(dir, { force: true, recursive: true }));
  const file = join(dir, 'window.json');
  const calls = [];
  const identity = await listen(createServer(async (req, res) => {
    assert.equal(req.url, '/clients-registrations/default');
    assert.equal(req.headers.authorization, 'Bearer synthetic-window');
    const chunks = [];
    for await (const chunk of req) chunks.push(chunk);
    const client = JSON.parse(Buffer.concat(chunks).toString());
    calls.push(client);
    res.writeHead(201, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ clientId: client.clientId, secret: 'synthetic-secret', registrationAccessToken: 'private' }));
  }), t);
  const host = await listen(createRegistrationServer(file, identity), t);
  const register = body => fetch(host + '/realms/healthos/clients-registrations/openid-connect', {
    method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body),
  });
  const redirect_uris = ['https://chatgpt.com/connector/oauth/synthetic'];
  assert.equal((await register({ redirect_uris })).status, 503);
  for (const metadata of [
    { redirect_uris: ['https://example.test/callback'] },
    { redirect_uris: ['https://chatgpt.com/connector/oauth/../example'] },
    { redirect_uris, grant_types: ['authorization_code', 'client_credentials'] },
    { redirect_uris, scope: 'realm-management' },
  ]) assert.equal((await register(metadata)).status, 400);
  assert.equal(calls.length, 0);
  await writeFile(file, JSON.stringify({ token: 'synthetic-window', expiresAt: Date.now() + 10000 }));
  const response = await register({ redirect_uris, scope: 'plans:read plans:write', serviceAccountsEnabled: true });
  assert.equal(response.status, 201);
  assert.equal(response.headers.get('cache-control'), 'no-store');
  const client = await response.json();
  assert.equal(client.client_secret, 'synthetic-secret');
  assert.equal(client.token_endpoint_auth_method, 'client_secret_basic');
  assert.equal(client.registration_access_token, undefined);
  assert.ok(!JSON.stringify(client).includes('private'));
  assert.deepEqual(calls[0].redirectUris, redirect_uris);
  assert.equal(calls[0].attributes['pkce.code.challenge.method'], 'S256');
  assert.equal(calls[0].consentRequired, true);
  assert.equal(calls[0].fullScopeAllowed, false);
  assert.equal(calls[0].serviceAccountsEnabled, false);
  assert.ok(!calls[0].defaultClientScopes.includes('plans:write'));
  const second = await (await register({ redirect_uris, token_endpoint_auth_method: 'none' })).json();
  assert.notEqual(second.client_id, client.client_id);
  assert.equal(second.client_secret, undefined);
  await writeFile(file, JSON.stringify({ token: 'synthetic-window', expiresAt: Date.now() - 1 }));
  assert.equal((await register({ redirect_uris })).status, 503);
  assert.equal(calls.length, 2);
});

test('OAuth discovery advertises scopes and methods supported by the ChatGPT registration route', async t => {
  const issuer = 'https://identity.example.test/realms/healthos';
  const host = await listen(createRegistrationServer(undefined, undefined, issuer), t);
  const path = '/.well-known/oauth-authorization-server/realms/healthos';
  const response = await fetch(host + path);
  assert.equal(response.status, 200);
  const metadata = await response.json();
  assert.equal(metadata.issuer, issuer);
  assert.equal(metadata.authorization_endpoint, issuer + '/protocol/openid-connect/auth');
  assert.equal(metadata.token_endpoint, issuer + '/protocol/openid-connect/token');
  assert.deepEqual(metadata.code_challenge_methods_supported, ['S256']);
  assert.ok(metadata.scopes_supported.includes('plans:write'));
  assert.ok(!metadata.scopes_supported.includes('roles'));
  for (const method of metadata.token_endpoint_auth_methods_supported) {
    const response = await fetch(host + new URL(metadata.registration_endpoint).pathname, {
      method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ redirect_uris: ['https://chatgpt.com/connector/oauth/test'],
        token_endpoint_auth_method: method, scope: metadata.scopes_supported.join(' ') }),
    });
    assert.equal(response.status, 503); // Valid metadata, registration window closed.
  }
});

test('permanent planner discovery uses Keycloak, refresh and the ChatGPT client document', async t => {
  const issuer = 'https://auth.example.test/realms/healthos';
  const host = await listen(createRegistrationServer(undefined, undefined, issuer, true), t);
  const meta = await (await fetch(host + '/.well-known/oauth-authorization-server/realms/healthos')).json();
  assert.equal(meta.issuer, issuer);
  assert.equal(meta.client_id_metadata_document_supported, true);
  assert.equal(meta.authorization_response_iss_parameter_supported, true);
  assert.equal(meta.token_endpoint, issuer + '/protocol/openid-connect/token');
  assert.ok(meta.grant_types_supported.includes('refresh_token'));
  assert.deepEqual(meta.token_endpoint_auth_methods_supported, ['none']);
  assert.deepEqual(meta.scopes_supported, ['openid', 'offline_access', 'plans:read', 'plans:write', 'health:read', 'health:write', 'profile']);
  assert.equal(meta.registration_endpoint, undefined);
  assert.equal((await fetch(host + '/realms/healthos/clients-registrations/openid-connect', { method: 'POST' })).status, 404);
});
