import assert from 'node:assert/strict';
import { randomUUID as id, randomBytes } from 'node:crypto';
import { test } from 'node:test';
import {
  createDatabase,
  ActivityService,
  HevyService,
  NutritionService,
  PostgresHealthRepository,
} from '@healthos/database';
import { HealthService } from '@healthos/domain';
import { loadEnvironment, AuthenticationError } from '@healthos/configuration';
import { buildApi } from '../dist/app.js';

test('account-bound Hevy import and explicit platform consent survive retries and keep assistant access separate', async () => {
  const url = process.env.NUTRITION_TEST_DATABASE_URL;
  assert.ok(url, 'Set NUTRITION_TEST_DATABASE_URL to an isolated, migrated database');
  const { db, close } = createDatabase(url),
    owner = id(),
    other = id(),
    secret = 'synthetic-test-key-' + id(),
    date = new Date().toISOString().slice(0, 10),
    iso = date + 'T08:00:00Z',
    q = { date, timeZone: 'UTC', days: 28 };
  const auth = (subject, clientId) => ({
    subject,
    clientId,
    scopes: new Set(['health:read', 'health:write']),
    requestId: id(),
  });
  const env = loadEnvironment({
    DATABASE_URL: url,
    REDIS_URL: 'redis://localhost',
    KEYCLOAK_ISSUER: 'http://localhost',
    KEYCLOAK_AUDIENCE: 'test',
    MCP_RESOURCE_URL: 'http://localhost/mcp',
    LOG_LEVEL: 'silent',
  });
  const verifier = {
    verify: async (token, req, scopes) => {
      if (!['app', 'other', 'ai', 'read'].includes(token))
        throw new AuthenticationError('Sign in', 'invalid_token');
      if (token === 'read' && scopes.includes('health:write'))
        throw new AuthenticationError('Read only', 'insufficient_scope');
      return auth(token === 'other' ? other : owner, token === 'ai' ? 'assistant' : 'healthos-mobile');
    },
  };
  const workout = (i, kg) => ({
    id: 'w' + i,
    title: 'Fixture session',
    start_time: iso,
    end_time: date + 'T09:00:00Z',
    updated_at: iso,
    exercises: [
      {
        title: 'Fixture lift',
        exercise_template_id: 'ex1',
        sets: [{ type: 'normal', weight_kg: kg, reps: 5 }],
      },
    ],
  });
  let incremental = false,
    limiting = false,
    initialLists = 0,
    calls = 0;
  let tokens = 0,
    blockNextPage = false;
  const waiting = Promise.withResolvers(),
    release = Promise.withResolvers();
  const fake = async (u, init) => {
    calls++;
    const path = u.pathname,
      page = Number(u.searchParams.get('page') || 1);
    if (path === '/api/token') {
      assert.equal(u.hostname, 'hevy.com');
      assert.equal(init.method, 'POST');
      const refresh = init.body.get('grant_type') === 'refresh_token';
      if (refresh) assert.equal(init.body.get('refresh_token'), 'fixture-refresh-' + tokens);
      tokens++;
      return Response.json({
        access_token: 'fixture-access',
        refresh_token: 'fixture-refresh-' + tokens,
        expires_in: 60,
      });
    }
    assert.equal(u.hostname, 'api.hevyapp.com');
    assert.equal(init.method ?? 'GET', 'GET');
    assert.ok(init.headers['api-key'] === secret || init.headers.Authorization === 'Bearer fixture-access');
    if (path.endsWith('/count')) return Response.json({ workout_count: 2 });
    if (limiting) return new Response('', { status: 429, headers: { 'retry-after': '120' } });
    let list = [],
      key = path.split('/').pop(),
      pages = 1;
    if (key === 'workouts') {
      if (blockNextPage) {
        blockNextPage = false;
        waiting.resolve();
        await release.promise;
      }
      initialLists++;
      pages = 2;
      list = [workout(page, 20 + page)];
    }
    if (key === 'events') {
      assert.ok(u.searchParams.has('since'));
      list = incremental
        ? [
            { type: 'deleted', id: 'w1', deleted_at: iso },
            { type: 'updated', workout: workout(2, 30) },
          ]
        : [];
    }
    if (key === 'routines') list = [{ id: 'r1', title: 'Routine', exercises: [] }];
    if (key === 'exercise_templates') list = [{ id: 'ex1', type: 'weight_reps', title: 'Fixture lift' }];
    if (key === 'body_measurements')
      list = [{ date, weight_kg: 80, fat_percent: 20, image_url: 'private-original' }];
    return Response.json({ page, page_count: pages, [key]: list });
  };
  const hevy = new HevyService(db, {
      fetcher: fake,
      encryptionKey: randomBytes(32).toString('base64'),
      clientId: 'fixture',
      clientSecret: 'fixture-secret',
      redirectUri: 'https://example.test/v1/activity/hevy/callback',
    }),
    activity = new ActivityService(db);
  const api = buildApi(
    env,
    new HealthService(new PostgresHealthRepository(db)),
    verifier,
    new NutritionService(db),
    undefined,
    undefined,
    undefined,
    activity,
    hevy,
  );
  const call = (method, path, payload, token = 'app') =>
    api.inject({ method, url: '/v1/activity/' + path, headers: { authorization: token }, payload });
  try {
    assert.equal((await call('POST', 'hevy/connect', { key: secret }, 'ai')).statusCode, 403);
    assert.equal((await call('POST', 'hevy/connect', { key: secret }, 'read')).statusCode, 403);
    assert.equal((await call('POST', 'hevy/connect', { key: secret })).json().connected, true);
    const [stored] = await db.$client`select secret from hevy_links where owner=${owner}`;
    assert.ok(stored && !stored.secret.includes(secret));
    assert.equal((await call('POST', 'hevy/sync')).json().failure, null);
    assert.equal(initialLists, 2);
    assert.equal((await call('GET', 'hevy/catalog')).json().records.length, 5);
    assert.equal((await call('GET', 'hevy/catalog', undefined, 'other')).json().records.length, 0);
    assert.equal((await call('POST', 'get_workout_history', q, 'ai')).json().workouts.length, 0);
    assert.equal((await call('PUT', 'hevy/sharing', { share: true })).statusCode, 200);
    assert.equal((await call('POST', 'get_workout_summary', q, 'ai')).json().volumeKg, 215);
    incremental = true;
    await call('POST', 'hevy/sync');
    await call('POST', 'hevy/sync');
    assert.equal(initialLists, 2);
    assert.equal((await call('POST', 'get_strength_progression', q, 'ai')).json().exercises[0].bestKg, 30);
    assert.equal((await call('POST', 'get_workout_history', q)).json().workouts.length, 1);
    limiting = true;
    assert.equal((await call('POST', 'hevy/sync')).json().failure, 'rate_limited');
    const before = calls;
    await call('POST', 'hevy/sync');
    assert.equal(calls, before);
    limiting = false;
    const input = { platform: 'healthConnect', device: id(), categories: ['steps'] },
      enable = (await call('POST', 'backup/enable', input)).json(),
      body = {
        consent: enable.consent,
        days: [{ metric: 'steps', day: date, value: 1234, source: 'Fixture watch' }],
      };
    assert.equal((await call('PUT', 'backup', body, 'other')).statusCode, 409);
    assert.equal((await call('PUT', 'backup', body)).statusCode, 200);
    assert.equal(
      (await call('PUT', 'backup', { ...body, days: [{ ...body.days[0], metric: 'sleep' }] })).statusCode,
      400,
    );
    assert.equal((await call('POST', 'get_step_history', q)).json().days[0].value, 1234);
    assert.equal((await call('POST', 'get_step_history', q, 'ai')).json().days.length, 0);
    assert.equal((await call('GET', 'backup', undefined, 'ai')).statusCode, 403);
    const replaced = (await call('POST', 'backup/enable', { ...input, device: id() })).json();
    assert.notEqual(replaced.consent, enable.consent);
    await call('DELETE', 'backup/' + enable.consent);
    assert.equal((await call('PUT', 'backup', body)).statusCode, 409);
    assert.equal((await call('GET', 'backup')).json().mirror.consent, replaced.consent);
    await call('DELETE', 'backup/' + replaced.consent);
    assert.equal((await call('GET', 'backup')).json().mirror, null);
    await call('DELETE', 'hevy');
    assert.deepEqual((await call('GET', 'hevy/catalog')).json().records, []);
    const oauth = (await call('POST', 'hevy/authorize')).json();
    const state = new URL(oauth.url).searchParams.get('state');
    assert.equal((await call('GET', 'hevy/callback?state=' + state + '&code=fixture')).statusCode, 200);
    assert.equal((await call('GET', 'hevy/callback?state=' + state + '&code=fixture')).statusCode, 400);
    await hevy.synchronizeDue();
    const linked = await hevy.status(owner);
    assert.ok(linked.lastSync);
    await hevy.sync(owner);
    assert.equal(tokens, 3);
    await call('DELETE', 'hevy?generation=' + id());
    assert.equal((await hevy.status(owner)).generation, linked.generation);
    await call('DELETE', 'hevy?generation=' + linked.generation);
    assert.equal((await hevy.status(owner)).connected, false);

    assert.equal((await call('GET', 'hevy', undefined, 'other')).json().connected, false);
    await hevy.connect(owner, secret);
    blockNextPage = true;
    const syncing = hevy.sync(owner);
    await waiting.promise;
    await hevy.disconnect(owner);
    await hevy.connect(owner, secret);
    release.resolve();
    await syncing;
    assert.equal((await hevy.status(owner)).lastSync, null);
    assert.deepEqual((await call('GET', 'hevy/catalog')).json().records, []);
    await hevy.disconnect(owner);
    // Importing activity must never create meals or food diary entries.
    assert.equal(
      (await new NutritionService(db).day(auth(owner, 'healthos-mobile'), date, 'UTC')).entries.length,
      0,
    );
  } finally {
    await api.close();
    await close();
  }
});
