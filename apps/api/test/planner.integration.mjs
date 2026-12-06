import assert from 'node:assert/strict';
import { randomUUID as id } from 'node:crypto';
import { test } from 'node:test';
import { createMealPlanSchema } from '@healthos/contracts';
import { createDatabase, NutritionService, PlanningService, PostgresHealthRepository } from '@healthos/database';
import { HealthService } from '@healthos/domain';
import { buildApi } from '../dist/app.js';
import { loadEnvironment } from '@healthos/configuration';

test('planner transactions, revisions, household groceries and consumed history are account scoped', async () => {
  const url = process.env.NUTRITION_TEST_DATABASE_URL;
  assert.ok(url, 'Use an isolated migrated PostgreSQL database');
  const { db, close } = createDatabase(url),
    planner = new PlanningService(db),
    health = new HealthService(new PostgresHealthRepository(db));
  const account = () => ({
    subject: id(),
    scopes: new Set(['plans:read', 'plans:write', 'health:write']),
    requestId: id(),
  });
  const a = account(),
    b = account();
  const env = loadEnvironment({
    DATABASE_URL: url,
    REDIS_URL: 'redis://localhost',
    KEYCLOAK_ISSUER: 'http://localhost',
    KEYCLOAK_AUDIENCE: 'test',
    MCP_RESOURCE_URL: 'http://localhost/mcp',
    LOG_LEVEL: 'silent',
  });
  const api = buildApi(
    env,
    health,
    {
      verify: async (token, _, scopes) => {
        const owner = token === 'a' ? a : b;
        assert.ok(scopes.every((s) => owner.scopes.has(s)));
        return owner;
      },
    },
    undefined,
    undefined,
    planner,
  );
  const date = '2032-03-08',
    week = { weekStartsOn: date },
    n = { caloriesKcal: 400, proteinGrams: 24, carbohydrateGrams: 40, fatGrams: 12, fiberGrams: null };
  const meal = {
    id: id(),
    name: 'Test bowl',
    category: 'lunch',
    portionDescription: 'One bowl',
    timeZone: 'America/Denver',
    scheduledAt: date + 'T19:00:00Z',
    nutrients: n,
    details: {
      household: 3,
      ingredients: [
        { name: 'Beans', amount: 100, unit: 'g', department: 'Produce' },
        { name: 'Beans', amount: 0.1, unit: 'kg' },
        { name: 'Salt', amount: 1, unit: 'tsp', excluded: true },
      ],
    },
  };
  const input = createMealPlanSchema.parse({
    id: id(),
    idempotencyKey: id(),
    ...week,
    timeZone: meal.timeZone,
    title: 'Test plan',
    meals: [
      meal,
      { ...meal, id: id(), details: { restaurant: true, ingredients: meal.details.ingredients } },
    ],
  });
  const command = (name, input, ctx = a) => planner.run(ctx, name, input);
  const edit = (record, revision, extra = {}) => ({ id: record, revision, mutationId: id(), ...extra });
  try {
    const [first, replay] = await Promise.all([
      health.createMealPlan(a, input),
      health.createMealPlan(a, input),
    ]);
    assert.equal(first.plan.id, replay.plan.id);
    assert.equal((await health.getDailyMealPlan(a, date, meal.timeZone)).length, 0);
    const consumption = {
      plannedMealId: meal.id,
      consumedAt: meal.scheduledAt,
      servings: 1,
      revision: 1,
      idempotencyKey: id(),
    };
    await assert.rejects(health.consumePlannedMeal(a, consumption), /published/);
    await assert.rejects(command('publish_meal_plan', edit(first.plan.id, 1), b), /not found/);
    await command('publish_meal_plan', edit(first.plan.id, 1));
    const res = await api.inject({
      method: 'POST',
      url: '/v1/planner/get_weekly_meal_plan',
      headers: { authorization: 'a' },
      payload: week,
    });
    assert.equal(res.statusCode, 200);
    assert.equal(typeof res.json().meals[0].scheduledAt, 'string');
    assert.ok(!res.body.includes('userSubject'));
    assert.equal((await command('get_weekly_meal_plan', week, b)).meals.length, 0);
    assert.equal((await health.getDailyMealPlan(a, date, meal.timeZone)).length, 2);
    const unknown = id(),
      uncertain = { id: unknown, name: 'Beans', amount: 100, unit: 'g', uncertain: true };
    await command('update_pantry_inventory', edit(id(), 0, { items: [uncertain] }));
    const generate = (confirmed) =>
      command('generate_grocery_list', {
        id: id(),
        mutationId: id(),
        title: 'Shopping',
        planIds: [first.plan.id],
        deductPantry: true,
        confirmedPantryIds: confirmed,
        round: true,
      });
    assert.equal((await generate([])).document.items[0].amount, 600);
    const list = await generate([unknown]);
    assert.equal(list.document.items.length, 1);
    assert.equal(list.document.items[0].amount, 500);
    await assert.rejects(command('get_grocery_list', { id: list.id }, b), /not found/);
    const toggle = edit(list.id, 1, { itemId: list.document.items[0].id, purchased: true });
    const [x, y] = await Promise.all([
      command('mark_grocery_item_purchased', toggle),
      command('mark_grocery_item_purchased', toggle),
    ]);
    assert.equal(x.revision, y.revision);
    assert.equal(x.document.items[0].purchased, true);
    await assert.rejects(command('mark_grocery_item_purchased', { ...toggle, mutationId: id() }), /changed/);
    const sharedClient = 'nourframe-chatgpt-' + id();
    const chatA = { ...a, clientId: sharedClient }, chatB = { ...b, clientId: sharedClient };
    assert.equal((await command('get_weekly_meal_plan', week, chatA)).meals.length, 2);
    assert.equal((await command('get_weekly_meal_plan', week, chatB)).meals.length, 0);
    assert.equal((await health.getFoodDiary(chatA, date, date)).length, 0);
    assert.equal((await health.getFoodDiary(chatB, date, date)).length, 0);
    const [c1, c2] = await Promise.all([
      health.consumePlannedMeal(a, consumption),
      health.consumePlannedMeal(a, consumption),
    ]);
    assert.equal(c1.log.id, c2.log.id);
    assert.equal(c1.log.nutrientsSnapshot.caloriesKcal, 400);
    assert.equal((await health.getFoodDiary(a, date, date)).length, 1);
    await assert.rejects(command('replace_planned_meal', edit(meal.id, 2, { meal })), /read-only/);
    assert.equal((await command('get_meal_plan_adherence', week)).percent, 50);
    assert.equal((await command('get_planned_nutrition_summary', week)).days[0].nutrients.fiberGrams, null);
    assert.equal((await command('get_plan_revisions', { id: first.plan.id })).revisions.length, 2);
    const second = input.meals[1];
    await command('replace_planned_meal', edit(second.id, 1, { meal: { ...meal, name: 'Substitute' } }));
    await command(
      'reschedule_planned_meal',
      edit(second.id, 2, { scheduledAt: '2032-03-09T19:00:00Z', timeZone: meal.timeZone }),
    );
    const copied = await command(
      'copy_weekly_meal_plan',
      edit(first.plan.id, 4, { newPlanId: id(), weekStartsOn: '2032-03-15', title: 'Next week' }),
    );
    const next = await command('get_weekly_meal_plan', { weekStartsOn: '2032-03-15' });
    assert.equal(copied.plan.status, 'draft');
    assert.equal(next.meals[0].scheduledAt.toISOString(), '2032-03-15T18:00:00.000Z');
    assert.equal(
      next.meals.every((m) => m.status === 'planned'),
      true,
    );
    await command('remove_planned_meal', edit(second.id, 3));
    const draft = await health.createMealPlan(a,{...input,id:id(),idempotencyKey:id(),meals:[{...meal,id:id()}]});
    const replacement=await command('replace_future_meal_plan',edit(draft.plan.id,1,{previousPlanId:first.plan.id,previousRevision:5,from:date}));
    assert.equal(replacement.plan.status,'published');
    assert.equal((await health.getFoodDiary(a,date,date)).length,1);
    const undone=await command('undo_planned_consumption',edit(meal.id,2));
    assert.equal(undone.voidedLogId,c1.log.id);
    assert.equal((await health.getFoodDiary(a,date,date)).length,0);
    await command('remove_planned_meal',edit(meal.id,3));
    assert.equal((await health.getDailyMealPlan(a,date,meal.timeZone)).length,1);
    const device = { installation: id(), platform: 'android', token: id() };
    await planner.registerDevice(a, device);
    await assert.rejects(planner.registerDevice(b, { ...device, token: id() }), /changed/);
    await planner.removeDevice(b, device.installation);
    await assert.rejects(planner.registerDevice(b, { ...device, token: id() }), /changed/);
    await planner.removeDevice(a, device.installation);
    const direct = await health.createMealPlan(chatA, { ...input, id: id(), idempotencyKey: id(),
      publish: true, meals: [{ ...meal, id: id() }] });
    assert.equal(direct.plan.status, 'published');
    assert.ok((await command('get_weekly_meal_plan', week, a)).plans.some(p => p.id === direct.plan.id));
    assert.ok(!(await command('get_weekly_meal_plan', week, chatB)).plans.some(p => p.id === direct.plan.id));
    assert.equal((await health.getFoodDiary(a, date, date)).length, 0);

    const nutrition = new NutritionService(db);
    const scheduled = direct.meals[0];
    const logged = await health.consumePlannedMeal(a,{...consumption,plannedMealId:scheduled.id,
      idempotencyKey:id(),revision:scheduled.revision});
    const correction = {id:logged.log.id,mutationId:id(),replacement:{servings:0.5,
      food:{name:'Half a bowl',portion:'One bowl',nutrients:n,verifiedAt:consumption.consumedAt},
      consumedAt:consumption.consumedAt,note:null}};
    await nutrition.correctDiary(a,correction);
    const planAfterEdit = (await command('get_weekly_meal_plan',week)).meals.find(m=>m.id===scheduled.id);
    assert.equal(planAfterEdit.status,'consumed');
    assert.equal(planAfterEdit.name,scheduled.name);
    assert.equal((await health.getFoodDiary(a,date,date))[0].plannedMealId,scheduled.id);
    await nutrition.correctDiary(a,{id:correction.mutationId,mutationId:id(),replacement:null});
    const available = (await command('get_weekly_meal_plan',week)).meals.find(m=>m.id===scheduled.id);
    assert.equal(available.status,'planned');
    assert.equal(available.revision,planAfterEdit.revision+1);
    assert.equal((await health.getFoodDiary(a,date,date)).length,0);
  } finally {
    await api.close();
    await close();
  }
});
