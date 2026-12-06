import assert from 'node:assert/strict';
import { generateKeyPairSync, randomUUID as id, sign } from 'node:crypto';
import { spawn } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { setTimeout as delay } from 'node:timers/promises';
import test from 'node:test';
import { AccountService, createDatabase, NutritionService, PlanningService, ProgressService, PostgresHealthRepository } from '@healthos/database';
import { HealthService } from '@healthos/domain';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';

const database = process.env.NUTRITION_TEST_DATABASE_URL;
const scopes = ['health:read', 'health:write', 'plans:read', 'plans:write'];
const clientId = 'https://chatgpt.com/oauth/client.json';
async function listen(server) {
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  return server.address().port;
}
const mutation = (idValue, revision, values = {}) => ({ id: idValue, mutationId: id(), revision, ...values });
const nutrients = { caloriesKcal: 400, proteinGrams: 20, carbohydrateGrams: 50, fatGrams: 10, fiberGrams: null };
const day = instant => instant.toISOString().slice(0, 10);

test('permanent authenticated connector over MCP Streamable HTTP', { skip: !database && 'requires isolated migrated PostgreSQL' }, async t => {
  const { db, close } = createDatabase(database);
  t.after(close);
  const accounts = new AccountService(db), planner = new PlanningService(db), progress = new ProgressService(db);
  const nutrition = new NutritionService(db), health = new HealthService(new PostgresHealthRepository(db));
  const mobile = { subject: id(), requestId: id(), clientId: 'healthos-mobile', scopes: new Set(scopes) };
  const other = { ...mobile, subject: id() };
  await accounts.setAssistant(mobile, true);
  await accounts.setAssistant(other, true);

  const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const key = { ...publicKey.export({ format: 'jwk' }), alg: 'RS256', kid: 'fixture' };
  const issuerServer = createServer((req, res) => {
    if (req.url !== '/protocol/openid-connect/certs') return res.writeHead(404).end();
    res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify({ keys: [key] }));
  });
  const issuer = 'http://127.0.0.1:' + await listen(issuerServer);
  t.after(() => issuerServer.close());
  const reservation = createServer();
  const port = Number(process.env.NOURFRAME_TEST_MCP_PORT) || await listen(reservation);
  if (reservation.listening) await new Promise(resolve => reservation.close(resolve));
  const origin = 'http://127.0.0.1:' + port;
  const resource = new URL('/mcp', process.env.NOURFRAME_TEST_PUBLIC_ORIGIN || origin).href;
  const child = spawn(process.execPath, [new URL('../dist/server.js', import.meta.url).pathname], {
    env: { NODE_ENV: 'test', DATABASE_URL: database, REDIS_URL: 'redis://localhost', KEYCLOAK_ISSUER: issuer,
      KEYCLOAK_AUDIENCE: resource, MCP_RESOURCE_URL: resource, MCP_HOST: '127.0.0.1', MCP_PORT: String(port),
      NOURFRAME_DOMAIN_PLANNER: 'true', AUTH_DEV_BYPASS: 'false', LOG_LEVEL: 'silent' },
    stdio: 'ignore',
  });
  const exit = once(child, 'exit');
  t.after(async () => { child.kill(); await exit; });
  let ready = false;
  for (let i = 0; i < 150 && child.exitCode === null; i++) {
    if (await fetch(origin + '/ready').then(r => r.ok, () => false)) { ready = true; break; }
    await delay(50);
  }
  assert.ok(ready, 'MCP server must start');
  function jwt(subject, permissions, overrides) {
    const encode = value => Buffer.from(JSON.stringify(value)).toString('base64url');
    const payload = { sub: subject, iss: issuer, aud: resource, azp: clientId, name: 'Example Member',
      scope: permissions.join(' '), exp: Math.floor(Date.now() / 1000) + 300, ...overrides };
    const signed = encode({ alg: 'RS256', kid: key.kid }) + '.' + encode(payload);
    return signed + '.' + sign('RSA-SHA256', Buffer.from(signed), privateKey).toString('base64url');
  }
  async function connect(ctx, permissions) {
    const client = new Client({ name: 'nourframe-compatibility-test', version: '1' });
    await client.connect(new StreamableHTTPClientTransport(new URL(resource), {
      requestInit: { headers: { Authorization: 'Bearer ' + jwt(ctx.subject, permissions) } },
    }));
    t.after(() => client.close());
    return client;
  }
  const client = await connect(mobile, [...scopes, 'profile']), second = await connect(other, scopes);
  const request = (client, name, args) => client.callTool({ name, arguments: args });
  async function call(name, args, as = client) {
    const response = await request(as, name, args);
    assert.ok(!response.isError, name + ': ' + response.content[0]?.text);
    assert.deepEqual(response.structuredContent, JSON.parse(response.content[0].text));
    return response.structuredContent;
  }
  async function denied(name, args, as = client) {
    assert.ok((await request(as, name, args)).isError, name + ' should fail');
  }
  await t.test('discovery, consent, audience, client and per-tool scope', async () => {
    const challenge = await fetch(resource, { method: 'POST' });
    assert.equal(challenge.status, 401);
    const metadata = challenge.headers.get('www-authenticate').match(/resource_metadata="([^"]+)"/)[1];
    assert.deepEqual(new Set((await (await fetch(metadata)).json()).scopes_supported), new Set(scopes));
    for (const [sub, override, status] of [[id(), {}, 403], [mobile.subject, { aud: 'another-resource' }, 401],
      [mobile.subject, { azp: 'healthos-mobile' }, 401]]) {
      const r = await fetch(resource, { headers: { Authorization: 'Bearer ' + jwt(sub, scopes, override) } });
      assert.equal(r.status, status);
    }
    const listed = (await client.listTools()).tools;
    assert.equal(listed.length, 18);
    for (const name of ['create_weekly_meal_plan', 'update_planned_meal']) {
      const schema = JSON.stringify(listed.find(tool => tool.name === name).inputSchema);
      for (const field of ['ingredients', 'instructions', 'restaurantName', 'orderInstructions']) {
        assert.ok(schema.includes('"' + field + '"'), name + ' should advertise ' + field);
      }
    }
    assert.ok(!listed.some(x => x.name === 'decide_nutrition_proposal'));
    for (const tool of listed) {
      const scope = tool._meta.securitySchemes[0].scopes[0];
      assert.ok(scopes.includes(scope));
      assert.equal(tool.inputSchema.type, 'object');
    }
    const legacy = await connect(mobile, ['plans:read', 'plans:write']);
    const r = await request(legacy, 'get_user_profile', {});
    assert.equal(r.isError, true);
    assert.match(r._meta['mcp/www_authenticate'][0], /scope="health:read"/);
  });

  const measuredAt = new Date(Date.now() - 1000).toISOString(), date = measuredAt.slice(0, 10);
  const range = { from: date, to: date }, query = { date, timeZone: 'UTC', days: 7 };
  const week = day(new Date(Date.now() + 8 * 86400000));
  const meal = () => ({ id: id(), name: 'Fixture lunch', scheduledAt: week + 'T12:00:00Z',
    timeZone: 'UTC', category: 'lunch', portionDescription: 'One serving', nutrients });
  const plan = (meals, publish = true) => call('create_weekly_meal_plan', {
    title: 'Fixture week', weekStartsOn: week, timeZone: 'UTC', meals, publish, idempotencyKey: id(),
  });
  const targets = { ...nutrients, caloriesKcal: 2200 };
  await nutrition.setTargets(mobile, { targets, revision: 0, mutationId: id() });
  const progressWrite = value => ({ id: id(), mutationId: id(), date, value });
  await progress.run(mobile, 'save_progress_goal', progressWrite({ mode: 'maintain', rateKgWeek: 0, eligible: true }));
  await t.test('log_weigh_in validates and records one audited measurement on concurrent replay', async () => {
    const input = { measuredAt, kilograms: 81, idempotencyKey: id() };
    await denied('log_weigh_in', { ...input, kilograms: -1 });
    const [a, b] = await Promise.all([call('log_weigh_in', input), call('log_weigh_in', input)]);
    assert.equal(a.id, b.id);
    const rows = await db.$client`select summary from audit_logs where user_subject=${mobile.subject} and entity_id=${a.id} and action='weigh_in.logged'`;
    assert.deepEqual([...rows], [{ summary: {} }]);
  });
  await t.test('get_weight_history returns measurements and trends for this account', async () => {
    const r = await call('get_weight_history', range);
    assert.equal(r.entries.length, 1); assert.equal(r.trend.average7, 81);
    assert.equal(r.trend.weeklyChange, null);
    assert.deepEqual((await call('get_weight_history', range, second)).entries, []);
  });
  await t.test('get_user_profile returns consented identity and measured baseline', async () => {
    const p = await call('get_user_profile', {});
    assert.equal(p.displayName, 'Example Member'); assert.equal(p.baseline.firstWeighIn.kilograms, 81);
    assert.equal(p.baseline.goal.value.mode, 'maintain');
    const empty = await call('get_user_profile', {}, second);
    assert.equal(empty.baseline.latestWeighIn, null); assert.equal(empty.displayName, null);
  });
  await t.test('get_nutrition_targets returns saved calories and macros', async () => {
    assert.deepEqual((await call('get_nutrition_targets', {})).targets, targets);
    assert.equal((await call('get_nutrition_targets', {}, second)).targets, null);
  });
  // Only this explicit mobile action creates a diary entry. Keep its snapshot across later planner changes.
  const logged = meal();
  await health.createMealPlan(mobile, { title: 'Fixture diary', timeZone: 'UTC', weekStartsOn: date,
    publish: true, meals: [{ ...logged, scheduledAt: measuredAt }], idempotencyKey: id() });
  await health.consumePlannedMeal(mobile, { plannedMealId: logged.id, consumedAt: measuredAt,
    revision: 1, idempotencyKey: id(), servings: 0.5 });
  const a = { ...meal(), details: { description: 'A warm bean bowl', ingredients: [
    { name: 'Beans', amount: 150, unit: 'g' }], instructions: 'Warm the beans.\nSpoon into a bowl.', prepMinutes: 2, cookMinutes: 5 } };
  const b = { ...meal(), details: { restaurant: true, restaurantName: 'Fixture cafe',
    orderInstructions: 'Order the small bean bowl with salsa on the side.' } };
  const original = await plan([a, b]);
  await t.test('a published recipe and restaurant order survive weekly and daily reads', async () => {
    const weekly = await call('get_weekly_meal_plan', { weekStartsOn: week });
    const daily = await call('get_daily_meal_plan', { date: week, timeZone: 'UTC' });
    for (const result of [weekly, daily]) {
      const recipe = result.meals.find(m => m.id === a.id).details;
      assert.equal(recipe.instructions, a.details.instructions);
      assert.equal(recipe.ingredients[0].amount, 150);
      assert.equal(recipe.cookMinutes, 5);
      const order = result.meals.find(m => m.id === b.id).details;
      assert.equal(order.restaurantName, b.details.restaurantName);
      assert.equal(order.orderInstructions, b.details.orderInstructions);
    }
  });
  await t.test('get_nutrition_history sums immutable consumed portions and preserves unknowns', async () => {
    const r = await call('get_nutrition_history', { from: date, to: week });
    assert.equal(r.entries.length, 1); assert.equal(r.entries[0].plannedMealId, logged.id);
    assert.equal(r.loggedTotals.caloriesKcal, 200); assert.equal(r.loggedTotals.fiberGrams, null);
    assert.deepEqual(await call('get_nutrition_history', range, second), { entries: [], loggedTotals: null });
  });
  await t.test('update_planned_meal enforces ownership and revision', async () => {
    const edit = mutation(a.id, 1, { meal: { ...a, name: 'Updated lunch', details: { ...a.details, instructions: 'Warm and serve with lime.' } } });
    await denied('update_planned_meal', edit, second);
    await call('update_planned_meal', edit);
    await denied('update_planned_meal', { ...edit, mutationId: id() });
    const r = await call('get_daily_meal_plan', { date: week, timeZone: 'UTC' });
    assert.equal(r.meals.find(m => m.id === a.id).name, 'Updated lunch');
    assert.equal(r.meals.find(m => m.id === a.id).details.instructions, 'Warm and serve with lime.');
  });
  await t.test('remove_planned_meal only removes scheduled meals', async () => {
    await denied('remove_planned_meal', mutation(logged.id, 2));
    const edit = mutation(b.id, 1);
    await call('remove_planned_meal', edit); await call('remove_planned_meal', edit);
    assert.deepEqual((await call('get_daily_meal_plan', { date: week, timeZone: 'UTC' })).meals.map(m => m.id), [a.id]);
  });
  await t.test('replace_weekly_meal_plan atomically publishes the draft once', async () => {
    const replacement = meal(), draft = await plan([replacement], false);
    const current = (await call('get_weekly_meal_plan', { weekStartsOn: week })).plans.find(p => p.id === original.plan.id);
    const input = mutation(draft.plan.id, draft.plan.revision, {
      previousPlanId: current.id, previousRevision: current.revision, from: week,
    });
    await denied('replace_weekly_meal_plan', { ...input, previousRevision: current.revision - 1 });
    await denied('replace_weekly_meal_plan', input, second);
    const [first, replay] = await Promise.all([call('replace_weekly_meal_plan', input), call('replace_weekly_meal_plan', input)]);
    assert.deepEqual(first, replay); assert.equal(first.plan.status, 'published');
    assert.deepEqual((await call('get_daily_meal_plan', { date: week, timeZone: 'UTC' })).meals.map(m => m.id), [replacement.id]);
    assert.equal((await call('get_nutrition_history', { from: date, to: week })).loggedTotals.caloriesKcal, 200);
  });
  const item = { id: id(), name: 'Fixture oats', amount: 1, unit: 'kg' };
  const list = await planner.run(mobile, 'create_grocery_list', { id: id(), mutationId: id(),
    list: { title: 'Fixture shopping', weekStartsOn: week, items: [item] } });
  await t.test('get_grocery_list reads one owned list', async () => {
    await denied('get_grocery_list', { id: list.id }, second);
    assert.equal((await call('get_grocery_list', { id: list.id })).document.items[0].amount, 1);
  });
  await t.test('update_grocery_list validates items, checks revision and replays', async () => {
    const edit = mutation(list.id, 1, { items: [{ ...item, amount: 2 }] });
    await denied('update_grocery_list', edit, second);
    await denied('update_grocery_list', { ...edit, items: [item, item] });
    const r = await call('update_grocery_list', edit);
    assert.deepEqual(r, await call('update_grocery_list', edit));
    await denied('update_grocery_list', { ...edit, mutationId: id() });
    assert.equal(r.revision, 2); assert.equal(r.document.items[0].amount, 2);
    assert.equal(r.document.title, list.document.title);
  });
  await t.test('get_activity_history reads weekly steps from the associated account', async () => {
    await progress.run(mobile, 'create_weekly_check_in', progressWrite({ steps: 3200 }));
    const r = await call('get_activity_history', query);
    assert.equal(r.weekly[0].averageDailySteps, 3200); assert.deepEqual(r.days, []);
    assert.deepEqual((await call('get_activity_history', query, second)).weekly, []);
  });
  await t.test('get_progress_summary includes weekly adherence and actual logged nutrition', async () => {
    const r = await call('get_progress_summary', query);
    assert.ok(r.week); assert.equal(r.weight.average7, 81);
    assert.equal(r.daily.length, 7); assert.equal(r.entries, undefined);
    assert.equal(r.daily.at(-1).nutrients.caloriesKcal, 200);
    assert.equal((await call('get_progress_summary', query, second)).daily.at(-1).consumed, 0);
  });
  await t.test('propose_nutrition_target_update requires explicit owner approval in the mobile client', async () => {
    const input = progressWrite({ caloriesKcal: 2250, reason: 'Fixture recommendation', targetRevision: 1 });
    const proposal = await call('propose_nutrition_target_update', input);
    assert.deepEqual(proposal, await call('propose_nutrition_target_update', input));
    assert.equal(proposal.value.status, 'pending');
    const decision = { ...mutation(proposal.id, 1), date, approve: true };
    await denied('decide_nutrition_proposal', decision);
    await assert.rejects(progress.run(other, 'decide_nutrition_proposal', decision));
    assert.equal((await call('get_nutrition_targets', {})).targets.caloriesKcal, 2200);
    await progress.run(mobile, 'decide_nutrition_proposal', decision);
    assert.equal((await call('get_nutrition_targets', {})).targets.caloriesKcal, 2250);
  });
  await t.test('initial and partial targets, revision conflicts, pending proposals, approval and replay', async () => {
    const get = () => call('get_nutrition_targets', {}, second);
    const proposal = (targetRevision, changes) => progressWrite({ ...changes, reason: 'Fixture reason', targetRevision });
    const submit = input => call('propose_nutrition_target_update', input, second);
    const decide = (p, approve = true) => ({ ...mutation(p.id, p.revision), date, approve });
    const apply = d => progress.run(other, 'decide_nutrition_proposal', d);
    const proposedFields = { caloriesKcal: 2110, proteinGrams: 135, carbohydrateGrams: 240, fatGrams: 65, fiberGrams: 29 };
    const definition = (await client.listTools()).tools.find(tool => tool.name === 'propose_nutrition_target_update');
    const schema = definition.inputSchema.properties.value;
    for (const field of Object.keys(proposedFields)) assert.ok(schema.properties[field], field);
    assert.deepEqual(new Set(schema.required), new Set(['reason', 'targetRevision']));
    assert.deepEqual(await get(), { targets: null, revision: 0, pendingProposals: [] });
    await denied('propose_nutrition_target_update', proposal(0, {}), second);
    await denied('propose_nutrition_target_update', proposal(1, { proteinGrams: 120 }), second);
    await denied('propose_nutrition_target_update', proposal(0, { fatGrams: -2 }), second);
    const initial = proposal(0, proposedFields);
    const [a, replay] = await Promise.all([submit(initial), submit(initial)]);
    assert.deepEqual(a, replay);
    const pending = await get();
    assert.equal(pending.revision, 0); assert.equal(pending.targets, null);
    assert.deepEqual(pending.pendingProposals.map(p => p.id), [a.id]);
    assert.equal(pending.pendingProposals[0].value.proteinGrams, 135);
    assert.ok(!(await call('get_nutrition_targets', {})).pendingProposals.some(p => p.id === a.id));
    await assert.rejects(progress.run(mobile, 'decide_nutrition_proposal', decide(a)));
    const competitor = await submit(proposal(0, { fiberGrams: 31 }));
    const approval = decide(a);
    const [first, again] = await Promise.all([apply(approval), apply(approval)]);
    assert.deepEqual(first, again);
    assert.deepEqual((await get()).targets, proposedFields);
    const diary = await nutrition.day(other, date, 'UTC');
    const phoneFixture = JSON.parse(await readFile(new URL('../../mobile/test/fixtures/approved-targets.json', import.meta.url), 'utf8'));
    assert.deepEqual({ targets: diary.targets, revision: diary.revision }, phoneFixture);
    assert.deepEqual(diary.entries, []);
    await assert.rejects(apply(decide(competitor)), /changed/);
    assert.deepEqual((await get()).pendingProposals.map(p => p.id), [competitor.id]);
    await apply(decide(competitor, false));
    assert.deepEqual((await get()).pendingProposals, []);
    await denied('propose_nutrition_target_update', proposal(0, { proteinGrams: 100 }), second);

    // A personal edit can also win the race. Preserve optional nutrients across a later partial approval.
    const stale = await submit(proposal(1, { fiberGrams: 32 }));
    const full = { ...proposedFields, sodiumMg: 1800, fiberMaxGrams: 40 };
    await nutrition.setTargets(other, { mutationId: id(), revision: 1, targets: full });
    await assert.rejects(apply(decide(stale)), /changed/);
    await apply(decide(stale, false));
    await denied('propose_nutrition_target_update', proposal(2, { fiberGrams: 41 }), second);
    const partial = await submit(proposal(2, { fatGrams: 0, proteinGrams: 145 }));
    const before = await get(); assert.deepEqual(before.targets, full);
    const decision = decide(partial);
    await apply(decision); await apply(decision);
    const final = await get();
    assert.deepEqual(final, { revision: 3, targets: { ...full, proteinGrams: 145, fatGrams: 0 }, pendingProposals: [] });
  });
  await t.test('initial macro-only approval leaves unspecified targets unknown', async () => {
    const fresh = { ...mobile, subject: id() };
    await accounts.setAssistant(fresh, true);
    const newcomer = await connect(fresh, scopes);
    const input = progressWrite({ fiberGrams: 30, reason: 'Fixture fiber goal', targetRevision: 0 });
    const p = await call('propose_nutrition_target_update', input, newcomer);
    await progress.run(fresh, 'decide_nutrition_proposal', { ...mutation(p.id, 1), date, approve: true });
    const saved = await call('get_nutrition_targets', {}, newcomer);
    assert.deepEqual(saved.targets, { caloriesKcal: null, proteinGrams: null, carbohydrateGrams: null, fatGrams: null, fiberGrams: 30 });
  });
  await t.test('save_coaching_review stores a single assistant-authored review', async () => {
    const input = progressWrite({ observations: 'Fixture observation', nutrition: 'Fixture recommendation' });
    const r = await call('save_coaching_review', input);
    assert.deepEqual(r, await call('save_coaching_review', input)); assert.equal(r.value.source, 'assistant');
    const history = await progress.run(mobile, 'get_coaching_history', query);
    assert.equal(history.entries.filter(e => e.id === input.id).length, 1);
    assert.equal(history.entries.find(e => e.id === input.id).value.nutrition, input.value.nutrition);
  });
});
