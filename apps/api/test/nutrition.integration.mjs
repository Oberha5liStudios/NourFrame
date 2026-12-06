// Run against an isolated migrated test database with NUTRITION_TEST_DATABASE_URL.
import assert from 'node:assert/strict';
import { randomUUID, generateKeyPairSync, sign } from 'node:crypto';
import { createServer } from 'node:http';
import { test } from 'node:test';
import { buildApi } from '../dist/app.js';
import { createDatabase, NutritionService, PostgresHealthRepository } from '@healthos/database';
import { AccessTokenVerifier, loadEnvironment } from '@healthos/configuration';
import { FoodProviders, HealthService } from '@healthos/domain';

test('nutrition routes isolate accounts, preserve immutable snapshots, and replay writes atomically', async () => {
  const url = process.env.NUTRITION_TEST_DATABASE_URL;
  assert.ok(url, 'Set NUTRITION_TEST_DATABASE_URL to an isolated, migrated database');
  const { db, close } = createDatabase(url);
  const key = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const jwks = createServer((req, res) =>
    res.end(
      JSON.stringify({ keys: [{ ...key.publicKey.export({ format: 'jwk' }), kid: 'test', alg: 'RS256' }] }),
    ),
  );
  await new Promise((resolve) => jwks.listen(0, '127.0.0.1', resolve));
  const issuer = 'http://127.0.0.1:' + jwks.address().port;
  const env = loadEnvironment({
    DATABASE_URL: url,
    REDIS_URL: 'redis://localhost',
    KEYCLOAK_ISSUER: issuer,
    KEYCLOAK_AUDIENCE: 'test',
    MCP_RESOURCE_URL: 'http://localhost/mcp',
    LOG_LEVEL: 'silent',
  });
  const token = (scope = 'health:read health:write') => {
    const encode = (v) => Buffer.from(JSON.stringify(v)).toString('base64url');
    const header = encode({ alg: 'RS256', kid: 'test' });
    const claims = encode({
      sub: randomUUID(),
      azp: 'healthos-mobile',
      iss: issuer,
      aud: 'test',
      exp: Math.floor(Date.now() / 1000) + 60,
      scope,
    });
    const data = header + '.' + claims;
    return (
      'Bearer ' + data + '.' + sign('RSA-SHA256', Buffer.from(data), key.privateKey).toString('base64url')
    );
  };
  const a = token(),
    b = token();
  const verifier = new AccessTokenVerifier(env);
  const api = buildApi(
    env,
    new HealthService(new PostgresHealthRepository(db)),
    verifier,
    new NutritionService(db),
    new FoodProviders(''),
  );
  const call = (method, path, payload, user = a) =>
    api.inject({ method, url: '/v1/nutrition/' + path, headers: { authorization: user }, payload });
  try {
    const docs = (await api.inject({ url: '/openapi.json' })).json();
    assert.ok(docs.paths['/v1/nutrition/diary']?.post);
    assert.ok(docs.paths['/v1/nutrition/diary/correct']?.post);
    const food = {
      name: 'Synthetic food',
      portion: '100 g',
      gramsPerServing: 100,
      state: 'raw',
      verifiedAt: '2026-01-01T00:00:00Z',
      nutrients: {
        caloriesKcal: 200,
        proteinGrams: 20,
        carbohydrateGrams: null,
        fatGrams: 0,
        fiberGrams: 4,
        ironMg: 2,
      },
    };
    const saved = { id: randomUUID(), mutationId: randomUUID(), revision: 0, food };
    assert.equal((await call('POST', 'library', saved)).statusCode, 200);
    assert.equal((await call('POST', 'library', saved, token('health:read'))).statusCode, 403);
    assert.equal((await call('GET', 'library/' + saved.id, undefined, b)).statusCode, 404);
    assert.equal((await call('GET', 'library', undefined, 'invalid')).statusCode, 401);
    assert.equal((await call('POST', 'library', { ...saved, mutationId: randomUUID() })).statusCode, 409);
    const log = {
      id: randomUUID(),
      consumedAt: '2026-03-09T05:59:00Z',
      food,
      quantity: { amount: 50, unit: 'g' },
    };
    const writes = await Promise.all([call('POST', 'diary', log), call('POST', 'diary', log)]);
    assert.ok(writes.every((r) => r.statusCode === 200));
    assert.deepEqual(writes[0].json(), writes[1].json());
    assert.equal(
      (await call('POST', 'diary', { ...log, quantity: { amount: 2, unit: 'serving' } })).statusCode,
      409,
    );
    assert.equal(
      (
        await call('POST', 'library', {
          ...saved,
          mutationId: randomUUID(),
          revision: 1,
          food: { ...food, name: 'Revised' },
        })
      ).statusCode,
      200,
    );
    const day = 'day?date=2026-03-08&timeZone=America%2FDenver';
    const report = (await call('GET', day)).json();
    assert.equal(report.entries.length, 1);
    assert.equal(report.entries[0].nameSnapshot, food.name);
    assert.equal(report.entries[0].plannedMealId, null);
    assert.equal(report.totals.caloriesKcal, 100);
    assert.equal(report.totals.carbohydrateGrams, null);
    assert.equal(report.totals.ironMg, 1);
    assert.equal((await call('GET', day, undefined, b)).json().entries.length, 0);
    assert.equal(
      (await call('GET', 'day?date=2026-03-09&timeZone=America%2FDenver')).json().entries.length,
      0,
    );
    assert.equal((await call('GET', 'day?date=2026-03-09&timeZone=Nope')).statusCode, 400);
    assert.equal(
      (await call('PUT', 'targets', { mutationId: randomUUID(), revision: 0, targets: food.nutrients }))
        .statusCode,
      200,
    );
    assert.deepEqual((await call('GET', 'targets', undefined, b)).json(), { targets: null, revision: 0 });
    const correction = { id: log.id, mutationId: randomUUID(), replacement: {
      food: { ...food, name: 'Corrected serving' }, servings: 2, consumedAt: log.consumedAt, note: 'fixture',
    } };
    assert.equal((await call('POST', 'diary/correct', correction, b)).statusCode, 404);
    assert.equal((await call('POST', 'diary/correct', correction, token('health:read'))).statusCode, 403);
    const corrected = await Promise.all([call('POST','diary/correct',correction),call('POST','diary/correct',correction)]);
    assert.ok(corrected.every(r => r.statusCode === 200));
    assert.deepEqual(corrected[0].json(),corrected[1].json());
    const after = (await call('GET',day)).json();
    assert.equal(after.entries.length,1);
    assert.equal(after.entries[0].nameSnapshot,'Corrected serving');
    assert.equal(after.totals.caloriesKcal,400);
    assert.equal(after.totals.carbohydrateGrams,null);
    assert.deepEqual(after.voidedIds,[log.id]);
    const [original] = await db.$client`select name_snapshot from food_logs where id=${log.id}`;
    assert.equal(original.name_snapshot, food.name);
    assert.equal((await call('POST','diary/correct',{...correction,mutationId:randomUUID()})).statusCode,409);
    const remove = {id:correction.mutationId,mutationId:randomUUID(),replacement:null};
    assert.equal((await call('POST','diary/correct',remove,b)).statusCode,404);
    assert.equal((await call('POST','diary/correct',remove)).statusCode,200);
    assert.equal((await call('POST','diary/correct',remove)).statusCode,200);
    assert.equal((await call('GET',day)).json().entries.length,0);
    assert.equal((await call('GET', 'search?query=peas')).json().status, 'disabled');
    assert.equal((await call('GET', 'barcode/abc')).statusCode, 400);
  } finally {
    await api.close();
    await close();
    await new Promise((resolve) => jwks.close(resolve));
  }
});
