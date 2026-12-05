import type { CreateMealPlanInput, LogWeighInInput } from '@healthos/contracts';
import type { FoodLogRecord, MealPlanRecord, PlannedMealRecord, UserContext, WeighInRecord } from './types.js';

export interface HealthRepository {
  createMealPlan(ctx: UserContext, input: CreateMealPlanInput): Promise<{ plan: MealPlanRecord; meals: PlannedMealRecord[] }>;
  findIdempotentResult<T>(ctx: UserContext, key: string, operation: string): Promise<T | null>;
  storeIdempotentResult<T>(ctx: UserContext, key: string, operation: string, result: T): Promise<void>;
  listMealsForLocalDate(ctx: UserContext, date: string, timeZone: string): Promise<PlannedMealRecord[]>;
  consumePlannedMeal(ctx: UserContext, input: {
    key:string; plannedMealId: string;
    consumedAt: string;
    servings: number;
    note: string | null;
    expectedRevision: number;
  }): Promise<{ meal: PlannedMealRecord; log: FoodLogRecord }>;
  listFoodLogs(ctx: UserContext, from: string, to: string): Promise<FoodLogRecord[]>;
  createWeighIn(ctx: UserContext, input: LogWeighInInput): Promise<WeighInRecord>;
  listWeighIns(ctx: UserContext, from: string, to: string): Promise<WeighInRecord[]>;
}

