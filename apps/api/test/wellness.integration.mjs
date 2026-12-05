import assert from 'node:assert/strict';
import { randomUUID as id } from 'node:crypto';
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

test('wellness sync isolates accounts, replays offline writes and exposes only consented GPS summaries', async () => {
  const url = process.env.NUTRITION_TEST_DATABASE_URL;
  assert.ok(url, 'Set NUTRITION_TEST_DATABASE_URL to an isolated, migrated database');
  const { db, close } = createDatabase(url),
    appUser = id(),
    otherUser = id(),
    walkId = id();
  const day = '2026-01-07',
    q = { date: day, timeZone: 'UTC', days: 7 };
  const verifier = {
    verify: async (token, requestId, scopes) => {
      if (token === 'readonly' && scopes.includes('health:write'))
        throw new AuthenticationError('Read only', 'insufficient_scope');
      return {
        subject: token === 'other' ? otherUser : appUser,
        clientId: token === 'assistant' ? 'assistant' : 'healthos-mobile',
        requestId,
        scopes: new Set(scopes),
      };
    },
  };
  const env = loadEnvironment({
    DATABASE_URL: url,
    REDIS_URL: 'redis://localhost',
    KEYCLOAK_ISSUER: 'http://localhost',
    KEYCLOAK_AUDIENCE: 'test',
    MCP_RESOURCE_URL: 'http://localhost/mcp',
    LOG_LEVEL: 'silent',
  });
  const nutrition = new NutritionService(db);
  const api = buildApi(
    env,
    new HealthService(new PostgresHealthRepository(db)),
    verifier,
    nutrition,
    undefined,
    undefined,
    undefined,
    new ActivityService(db),
    new HevyService(db, {}),
  );
  const call = (method, path, payload, token = 'app') =>
    api.inject({ method, url: '/v1/activity/' + path, headers: { authorization: token }, payload });
  const value = {
    kind: 'walk',
    start: day + 'T09:00:00Z',
    end: day + 'T09:20:00Z',
    activeMs: 1020000,
    meters: 1300,
    ascent: null,
    kcal: null,
    shareSummary: false,
  };
  const add = { id: walkId, mutationId: id(), kind: 'walk', day, revision: 0, value };
  try {
    assert.equal((await call('POST', 'wellness', add, 'readonly')).statusCode, 403);
    assert.equal((await call('POST', 'wellness', add, 'assistant')).statusCode, 403);
    const saved = (await call('POST', 'wellness', add)).json();
    assert.deepEqual(saved, { id: walkId, revision: 1 });
    assert.deepEqual((await call('POST', 'wellness', add)).json(), saved);
    assert.equal((await call('POST', 'wellness', { ...add, value: null })).statusCode, 409);
    assert.equal((await call('GET', 'wellness/' + walkId, undefined, 'other')).json().entry, null);
    assert.equal((await call('GET', 'wellness', undefined, 'assistant')).statusCode, 403);
    const prior = (await call('GET', 'wellness')).json();
    assert.equal(prior.rows.length, 1);
    for (const [name, key] of [
      ['get_walk_history', 'walks'],
      ['get_activity_history', 'workouts'],
    ]) {
      assert.equal((await call('POST', name, q, 'assistant')).json()[key].length, 0);
      assert.equal((await call('POST', name, q)).json()[key][0].meters, 1300);
    }
    const backup = {
      ...add,
      revision: 1,
      mutationId: id(),
      value: {
        ...value,
        shareSummary: true,
        route: [
          [0, 0, 1],
          [0, 0.001, 1],
        ],
      },
    };
    assert.equal((await call('POST', 'wellness', backup)).json().revision, 2);
    const replay = { ...add, revision: 1, mutationId: id(), supersedes: backup.mutationId };
    assert.equal((await call('POST', 'wellness', replay)).json().revision, 2);
    for (const [name, key] of [
      ['get_walk_history', 'walks'],
      ['get_activity_history', 'workouts'],
    ]) {
      const [summary] = (await call('POST', name, q, 'assistant')).json()[key];
      assert.equal(summary.minutes, 17);
      assert.ok(!('route' in summary));
      assert.equal((await call('POST', name, q, 'other')).json()[key].length, 0);
    }
    assert.equal(
      (await call('POST', 'wellness', { ...add, revision: 2, mutationId: id() })).json().revision,
      3,
    );
    assert.equal((await call('POST', 'get_walk_history', q, 'assistant')).json().walks.length, 0);
    assert.ok(!('route' in (await call('GET', 'wellness/' + walkId)).json().entry.value));
    const other = { ...add, kind: 'water', value: { kind: 'water', ml: 250, at: value.start } };
    assert.equal((await call('POST', 'wellness', other, 'other')).json().revision, 1);
    assert.equal(
      (
        await call('POST', 'wellness', {
          ...other,
          id: id(),
          mutationId: id(),
          value: { ...other.value, ml: -1 },
        })
      ).statusCode,
      400,
    );
    assert.equal(
      (await call('POST', 'wellness', { ...add, revision: 3, mutationId: id(), value: null })).json()
        .revision,
      4,
    );
    const delta = (await call('GET', 'wellness?after=' + prior.cursor)).json();
    assert.deepEqual(
      delta.rows.map((x) => [x.id, x.revision, x.value]),
      [[walkId, 4, null]],
    );
    assert.equal((await call('GET', 'wellness?after=' + delta.cursor)).json().rows.length, 0);
    assert.equal((await call('GET', 'wellness/' + walkId, undefined, 'other')).json().entry.value.ml, 250);
    const diary = await nutrition.day({ subject: appUser }, day, 'UTC');
    assert.equal(diary.entries.length, 0);
    assert.equal(diary.targets, null);
  } finally {
    await api.close();
    await close();
  }
});
