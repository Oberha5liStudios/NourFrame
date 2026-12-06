import assert from 'node:assert/strict';
import { randomUUID as id } from 'node:crypto';
import { test } from 'node:test';
import {
  AccountService,
  createDatabase,
  NutritionService,
  PostgresHealthRepository,
} from '@healthos/database';
import { HealthService } from '@healthos/domain';
import { AuthenticationError, loadEnvironment } from '@healthos/configuration';
import { buildApi } from '../dist/app.js';

test('private account lifecycle covers export, consent, revocation, retention and durable erasure', async () => {
  const url = process.env.NUTRITION_TEST_DATABASE_URL;
  assert.ok(url);
  const { db, close } = createDatabase(url),
    accounts = new AccountService(db),
    owner = id(),
    other = id();
  const env = loadEnvironment({
    DATABASE_URL: url,
    REDIS_URL: 'redis://localhost',
    KEYCLOAK_ISSUER: 'http://localhost',
    KEYCLOAK_AUDIENCE: 'test',
    MCP_RESOURCE_URL: 'http://localhost/mcp',
    LOG_LEVEL: 'silent',
  });
  const verify = {
    verify: async (token, requestId, scopes) => {
      const subject = token === 'B' ? other : owner;
      if ((await accounts.status(subject)).closed) throw new AuthenticationError('Closed', 'account_closed');
      if (token === 'read' && scopes.includes('health:write'))
        throw new AuthenticationError('Read only', 'insufficient_scope');
      return {
        subject,
        requestId,
        clientId: token === 'assistant' ? 'assistant' : 'healthos-mobile',
        scopes: new Set(scopes),
      };
    },
  };
  const nutrition = new NutritionService(db),
    api = buildApi(
      env,
      new HealthService(new PostgresHealthRepository(db)),
      verify,
      nutrition,
      undefined,
      undefined,
      undefined,
      undefined,
      undefined,
      accounts,
    );
  const call = (method, path, token = 'A', payload) =>
    api.inject({ method, url: '/v1/account' + path, headers: { authorization: token }, payload });
  try {
    assert.equal((await call('GET', '')).json().assistantAccess, false);
    assert.equal((await call('PUT', '/assistant', 'A', { enabled: true })).statusCode, 200);
    assert.equal((await call('GET', '')).json().assistantAccess, true);
    assert.equal((await call('GET', '', 'B')).json().assistantAccess, false);
    assert.equal((await call('PUT', '/assistant', 'assistant', { enabled: true })).statusCode, 403);
    assert.equal((await call('PUT', '/assistant', 'read', { enabled: false })).statusCode, 403);
    assert.equal((await call('PUT', '/assistant', 'A', { enabled: false })).json().assistantAccess, false);
    await db.$client`insert into users(subject) values(${other})`;
    const versions = async (token = 'A') => {
      const response = await call('GET', '/sync-versions', token);
      assert.equal(response.statusCode, 200);
      return response.json();
    };
    assert.equal((await call('GET', '/sync-versions', 'assistant')).statusCode, 403);
    const initial = await versions(), outside = await versions('B');
    assert.deepEqual(initial, {nutrition: '0', wellness: '0', training: '0'});
    const planId = id();
    await db.$client`insert into meal_plans(id,user_subject,week_starts_on,time_zone,title,status)
      values(${planId},${owner},'2026-01-05','UTC','Fixture','published')`;
    const changed = await versions();
    assert.notEqual(changed.nutrition, initial.nutrition);
    assert.deepEqual(await versions(), changed);
    assert.deepEqual(await versions('B'), outside);
    assert.equal((await nutrition.day({ subject: owner }, '2026-01-05', 'UTC')).entries.length, 0);
    await assert.rejects(db.$client.begin(async tx => {
      await tx`update meal_plans set title='Rollback fixture' where id=${planId}`;
      throw Error('rollback fixture');
    }), /rollback fixture/);
    assert.deepEqual(await versions(), changed);
    await db.$client`delete from meal_plans where id=${planId}`;
    assert.notEqual((await versions()).nutrition, changed.nutrition);
    for (const [subject, ml] of [
      [owner, 250],
      [other, 777],
    ])
      await db.$client`insert into wellness_entries(owner,id,kind,day,revision,value) values(${subject},${id()},'water',current_date,1,${JSON.stringify({ kind: 'water', ml })}::jsonb)`;
    await db.$client`insert into hevy_links(owner,generation,secret) values(${owner},${id()},'private-fixture-credential')`;
    assert.notEqual((await versions()).wellness, initial.wellness);
    assert.notEqual((await versions()).training, initial.training);
    assert.equal((await versions('B')).training, outside.training);
    const [old] =
      await db.$client`insert into audit_logs(id,user_subject,request_id,action,entity_type,entity_id,summary,created_at) values(gen_random_uuid(),${owner},'old','record','fixture','self','{}',now()-interval '4000 days') returning id`;
    await accounts.maintain(3650, async () => {});
    assert.equal((await db.$client`select 1 from audit_logs where id=${old.id}`).length, 0);
    const exported = await call('GET', '/export');
    assert.equal(exported.statusCode, 200);
    assert.match(exported.headers['cache-control'], /no-store/);
    const lines = exported.body
      .trim()
      .split('\n')
      .map((s) => JSON.parse(s));
    assert.equal(lines.at(-1).complete, true);
    assert.deepEqual(
      lines.filter((x) => x.collection === 'wellness_entries').map((x) => x.data.value.ml),
      [250],
    );
    assert.ok(!exported.body.includes('private-fixture-credential'));
    assert.equal((await call('GET', '/export', 'assistant')).statusCode, 403);
    assert.equal((await call('DELETE', '', 'A', { confirmation: 'no' })).statusCode, 400);
    assert.equal((await call('DELETE', '', 'assistant', { confirmation: 'DELETE' })).statusCode, 403);
    assert.equal((await call('DELETE', '', 'A', { confirmation: 'DELETE' })).statusCode, 202);
    assert.equal((await call('GET', '')).statusCode, 410);
    assert.equal((await db.$client`select 1 from users where subject=${owner}`).length, 0);
    assert.equal((await db.$client`select 1 from hevy_links where owner=${owner}`).length, 0);
    await assert.rejects(db.$client`insert into users(subject) values(${owner})`, (e) => e.code === '23514');
    assert.equal(
      (await db.$client`select count(*)::int as n from wellness_entries where owner=${other}`)[0].n,
      1,
    );
    assert.equal((await nutrition.day({ subject: other }, '2026-01-01', 'UTC')).entries.length, 0);
    let cleaned = false;
    await accounts.maintain(90, async (subject) => {
      if (subject === owner) cleaned = true;
    });
    assert.ok(cleaned);
    assert.equal((await db.$client`select 1 from account_erasures where pending_subject=${owner}`).length, 0);
    assert.equal((await api.inject({ url: '/account-deletion' })).statusCode, 200);
  } finally {
    await api.close();
    await close();
  }
});

test('indexed food names preserve literal substring matching and account boundaries', async () => {
  const { db, close } = createDatabase(process.env.NUTRITION_TEST_DATABASE_URL),
    subject = id(),
    other = id();
  try {
    const service = new NutritionService(db);
    for (const who of [subject, other]) {
      await db.$client`insert into users(subject) values(${who})`;
      for (const name of ['50%_Quince', '50x_Quince', '50%zQuince'])
        await db.$client`insert into library_foods(user_subject,id,revision,food) values(${who},${id()},1,${JSON.stringify({ name })}::jsonb)`;
    }
    const result = await service.library({ subject }, { query: '%_qUin' });
    assert.deepEqual(
      result.foods.map((v) => v.food.name),
      ['50%_Quince'],
    );
  } finally {
    await close();
  }
});
