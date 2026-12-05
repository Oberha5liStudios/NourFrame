import { randomUUID } from 'node:crypto';
import type { ConsumePlannedMealInput, CreateMealPlanInput, LogWeighInInput } from '@healthos/contracts';
import type { HealthRepository } from './repositories.js';
import { scaleNutrients } from './nutrition.js';
import type { FoodLogRecord, UserContext } from './types.js';

export class HealthService {
  constructor(private readonly repository: HealthRepository) {}

  async createMealPlan(ctx: UserContext, input: CreateMealPlanInput) {
    return this.idempotent(ctx, input.idempotencyKey, 'createMealPlan', () =>
      this.repository.createMealPlan(ctx, {
        ...input,
        id: input.id ?? randomUUID(),
        meals: input.meals.map((meal) => ({ ...meal, id: meal.id ?? randomUUID() })),
      }),
    );
  }

  getDailyMealPlan(ctx: UserContext, date: string, timeZone: string) {
    return this.repository.listMealsForLocalDate(ctx, date, timeZone);
  }

  async consumePlannedMeal(ctx: UserContext, input: ConsumePlannedMealInput) {
    return this.idempotent(ctx, input.idempotencyKey, 'consumePlannedMeal', () =>
      this.repository.consumePlannedMeal(ctx, {
        key:input.idempotencyKey, plannedMealId: input.plannedMealId,
        consumedAt: input.consumedAt,
        servings: input.servings,
        note: input.note ?? null,
        expectedRevision: input.revision,
      }),
    );
  }

  getFoodDiary(ctx: UserContext, from: string, to: string): Promise<FoodLogRecord[]> {
    return this.repository.listFoodLogs(ctx, from, to);
  }

  async logWeighIn(ctx: UserContext, input: LogWeighInInput) {
    return this.idempotent(ctx, input.idempotencyKey, 'logWeighIn', () =>
      this.repository.createWeighIn(ctx, { ...input, id: input.id ?? randomUUID() }),
    );
  }

  getWeightHistory(ctx: UserContext, from: string, to: string) {
    return this.repository.listWeighIns(ctx, from, to);
  }

  previewConsumption(nutrients: FoodLogRecord['nutrientsSnapshot'], servings: number) {
    return scaleNutrients(nutrients, servings);
  }

  private async idempotent<T>(ctx: UserContext, key: string, operation: string, action: () => Promise<T>): Promise<T> {
    const existing = await this.repository.findIdempotentResult<T>(ctx, key, operation);
    if (existing !== null) return existing;
    const result = await action();
    await this.repository.storeIdempotentResult(ctx, key, operation, result);
    return result;
  }
}

