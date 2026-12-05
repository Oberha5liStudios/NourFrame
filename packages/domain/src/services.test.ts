import type { CreateMealPlanInput, LogWeighInInput } from '@healthos/contracts';
import { describe, expect, it } from 'vitest';
import type { HealthRepository } from './repositories.js';
import { HealthService } from './services.js';
import { DomainError, type FoodLogRecord, type MealPlanRecord, type PlannedMealRecord, type UserContext, type WeighInRecord } from './types.js';
import { scaleNutrients } from './nutrition.js';

const userA: UserContext = { subject: 'user-a', scopes: new Set(), requestId: 'request-a' };
const userB: UserContext = { subject: 'user-b', scopes: new Set(), requestId: 'request-b' };

describe('meal plan vertical slice', () => {
  it('keeps planned and consumed meals distinct and snapshots nutrition', async () => {
    const repository = new MemoryRepository();
    const service = new HealthService(repository);
    const created = await service.createMealPlan(userA, planInput());

    expect(created.meals[0]?.status).toBe('planned');
    expect(await service.getFoodDiary(userA, '2026-12-01', '2026-12-31')).toEqual([]);

    const consumed = await service.consumePlannedMeal(userA, {
      idempotencyKey: 'consume-0001',
      plannedMealId: created.meals[0]!.id,
      consumedAt: '2026-12-04T19:05:00.000Z',
      servings: 0.5,
      revision: 1,
    });

    expect(consumed.meal.status).toBe('consumed');
    expect(consumed.log.nutrientsSnapshot).toEqual({ caloriesKcal: 300, proteinGrams: 30, carbohydrateGrams: null, fatGrams: 10, fiberGrams: 4 });
    expect(created.meals[0]?.nutrients.caloriesKcal).toBe(600);
  });

  it('scopes reads and mutations to the authenticated subject', async () => {
    const repository = new MemoryRepository();
    const service = new HealthService(repository);
    const created = await service.createMealPlan(userA, planInput());
    expect(await service.getDailyMealPlan(userB, '2026-12-04', 'America/Denver')).toEqual([]);
    await expect(service.consumePlannedMeal(userB, {
      idempotencyKey: 'consume-0002', plannedMealId: created.meals[0]!.id,
      consumedAt: '2026-12-04T19:05:00.000Z', servings: 1, revision: 1,
    })).rejects.toMatchObject({ code: 'NOT_FOUND' });
  });

  it('returns the first mutation result for an idempotent retry', async () => {
    const repository = new MemoryRepository();
    const service = new HealthService(repository);
    const input = planInput();
    const first = await service.createMealPlan(userA, input);
    const second = await service.createMealPlan(userA, input);
    expect(second.plan.id).toBe(first.plan.id);
    expect(repository.plans).toHaveLength(1);
  });
});

function planInput(): CreateMealPlanInput {
  return {
    idempotencyKey: 'meal-plan-0001',
    weekStartsOn: '2026-11-30',
    timeZone: 'America/Denver',
    title: 'Test plan',
    publish: true,
    meals: [{
      scheduledAt: '2026-12-04T19:00:00.000Z', timeZone: 'America/Denver', category: 'lunch',
      name: 'Verified test meal', portionDescription: 'One serving',
      nutrients: { caloriesKcal: 600, proteinGrams: 60, carbohydrateGrams: null, fatGrams: 20, fiberGrams: 8 },
    }],
  };
}

class MemoryRepository implements HealthRepository {
  readonly plans: MealPlanRecord[] = [];
  readonly meals: PlannedMealRecord[] = [];
  readonly logs: FoodLogRecord[] = [];
  private readonly idempotency = new Map<string, unknown>();

  async createMealPlan(ctx: UserContext, input: CreateMealPlanInput) {
    const plan: MealPlanRecord = { id: input.id!, userSubject: ctx.subject, weekStartsOn: input.weekStartsOn,
      timeZone: input.timeZone, title: input.title, status: input.publish ? 'published' : 'draft', revision: 1, createdAt: new Date().toISOString() };
    const meals = input.meals.map<PlannedMealRecord>((meal) => ({ id: meal.id!, mealPlanId: plan.id, userSubject: ctx.subject,
      scheduledAt: meal.scheduledAt, timeZone: meal.timeZone, category: meal.category, name: meal.name,
      portionDescription: meal.portionDescription, nutrients: meal.nutrients, status: 'planned', revision: 1 }));
    this.plans.push(plan); this.meals.push(...meals);
    return { plan, meals };
  }

  async findIdempotentResult<T>(ctx: UserContext, key: string, operation: string) {
    return (this.idempotency.get(`${ctx.subject}:${operation}:${key}`) as T | undefined) ?? null;
  }
  async storeIdempotentResult<T>(ctx: UserContext, key: string, operation: string, result: T) {
    this.idempotency.set(`${ctx.subject}:${operation}:${key}`, result);
  }
  async listMealsForLocalDate(ctx: UserContext, date: string) {
    return this.meals.filter((meal) => meal.userSubject === ctx.subject && meal.scheduledAt.startsWith(date));
  }
  async consumePlannedMeal(ctx: UserContext, input: { plannedMealId: string; consumedAt: string; servings: number; note: string | null; expectedRevision: number }) {
    const meal = this.meals.find((candidate) => candidate.id === input.plannedMealId && candidate.userSubject === ctx.subject);
    if (!meal) throw new DomainError('Planned meal not found', 'NOT_FOUND');
    if (meal.revision !== input.expectedRevision) throw new DomainError('Revision conflict', 'CONFLICT');
    meal.status = 'consumed'; meal.revision += 1;
    const log: FoodLogRecord = { id: `log-${this.logs.length + 1}`, userSubject: ctx.subject, plannedMealId: meal.id,
      consumedAt: input.consumedAt, nameSnapshot: meal.name, portionSnapshot: meal.portionDescription,
      nutrientsSnapshot: scaleNutrients(meal.nutrients, input.servings), servings: input.servings,
      note: input.note, createdAt: new Date().toISOString() };
    this.logs.push(log);
    return { meal, log };
  }
  async listFoodLogs(ctx: UserContext) { return this.logs.filter((log) => log.userSubject === ctx.subject); }
  async createWeighIn(_ctx: UserContext, _input: LogWeighInInput): Promise<WeighInRecord> { throw new Error('not used'); }
  async listWeighIns(): Promise<WeighInRecord[]> { return []; }
}

