import { mutation } from './mutation.js';
import type { DiaryInput, LibraryQuery, SaveFood, SaveTargets } from '@healthos/contracts';
import {
  DomainError,
  prepareFood,
  scaleNutrients,
  servingFactor,
  sumNutrientsStrict,
  type UserContext,
} from '@healthos/domain';
import { and, asc, eq, gt, sql } from 'drizzle-orm';
import type { createDatabase } from './repository.js';
import { foodLogs, libraryFoods, nutritionTargets } from './schema.js';

type DB = ReturnType<typeof createDatabase>['db'];
const conflict = () => new DomainError('A newer revision exists. Refresh before saving.', 'CONFLICT');

export class NutritionService {
  constructor(private db: DB) {}
  async library(ctx: UserContext, query: LibraryQuery) {
    const pattern = query.query ? '%' + query.query.replace(/[\\%_]/g, '\\$&') + '%' : undefined;
    const rows = await this.db
      .select({ id: libraryFoods.id, revision: libraryFoods.revision, food: libraryFoods.food })
      .from(libraryFoods)
      .where(
        and(
          eq(libraryFoods.userSubject, ctx.subject),
          query.after ? gt(libraryFoods.id, query.after) : undefined,
          query.kind ? sql`${libraryFoods.food}->>'kind' = ${query.kind}` : undefined,
          pattern
            ? sql`lower(${libraryFoods.food}->>'name') like lower(${pattern})`
            : undefined,
        ),
      )
      .orderBy(asc(libraryFoods.id))
      .limit(101);
    return { foods: rows.slice(0, 100), next: rows.length > 100 ? rows[99]!.id : null };
  }
  async detail(ctx: UserContext, id: string) {
    const [row] = await this.db
      .select({ id: libraryFoods.id, revision: libraryFoods.revision, food: libraryFoods.food })
      .from(libraryFoods)
      .where(and(eq(libraryFoods.userSubject, ctx.subject), eq(libraryFoods.id, id)));
    if (!row) throw new DomainError('Food not found', 'NOT_FOUND');
    return row;
  }
  save(ctx: UserContext, input: SaveFood) {
    return mutation(this.db, 'nutrition', ctx, 'library.save', input.mutationId, input.id, input, async (tx) => {
      const food = prepareFood(input.food);
      const record = { id: input.id, revision: input.revision + 1, food };
      const rows =
        input.revision === 0
          ? await tx
              .insert(libraryFoods)
              .values({ ...record, userSubject: ctx.subject })
              .onConflictDoNothing()
              .returning({ id: libraryFoods.id })
          : await tx
              .update(libraryFoods)
              .set({ food, revision: record.revision })
              .where(
                and(
                  eq(libraryFoods.userSubject, ctx.subject),
                  eq(libraryFoods.id, input.id),
                  eq(libraryFoods.revision, input.revision),
                ),
              )
              .returning({ id: libraryFoods.id });
      if (!rows.length) throw conflict();
      return record;
    });
  }
  log(ctx: UserContext, input: DiaryInput) {
    return mutation(this.db, 'nutrition', ctx, 'diary.log', input.id, input.id, input, async (tx) => {
      const servings = servingFactor(input.food, input.quantity);
      const row = {
        id: input.id,
        plannedMealId: null,
        consumedAt: new Date(input.consumedAt).toISOString(),
        nameSnapshot: input.food.name,
        portionSnapshot: input.food.portion,
        nutrientsSnapshot: scaleNutrients(input.food.nutrients, servings),
        servings,
        sourceSnapshot: input.food,
        mealOrigin:input.food.mealOrigin,
        note: input.note ?? null,
      };
      const saved = await tx
        .insert(foodLogs)
        .values({
          ...row,
          userSubject: ctx.subject,
          consumedAt: new Date(row.consumedAt),
          servings: String(servings),
        })
        .onConflictDoNothing()
        .returning({ id: foodLogs.id });
      if (!saved.length) throw conflict();
      return row;
    });
  }
  async day(ctx: UserContext, date: string, zone: string) {
    const rows = await this.db
      .select()
      .from(foodLogs)
      .where(
        and(
          eq(foodLogs.userSubject, ctx.subject),
          sql`${foodLogs.consumedAt} >= (${date}::date::timestamp AT TIME ZONE ${zone})
       AND ${foodLogs.consumedAt} < ((${date}::date + 1)::timestamp AT TIME ZONE ${zone})`,
        ),
      )
      .orderBy(asc(foodLogs.consumedAt));
    const entries = rows.filter(r=>!r.voidedAt).map(({ userSubject, createdAt, consumedAt, servings, voidedAt, ...rest }) => ({
      ...rest,
      consumedAt: consumedAt.toISOString(),
      servings: Number(servings),
    }));
    return {
      entries,
      voidedIds:rows.filter(r=>r.voidedAt).map(r=>r.id),
      totals: sumNutrientsStrict(entries.map((e) => e.nutrientsSnapshot)),
      ...(await this.targets(ctx)),
    };
  }
  async targets(ctx: UserContext) {
    const [row] = await this.db
      .select({ targets: nutritionTargets.targets, revision: nutritionTargets.revision })
      .from(nutritionTargets)
      .where(eq(nutritionTargets.userSubject, ctx.subject));
    return row ?? { targets: null, revision: 0 };
  }
  setTargets(ctx: UserContext, input: SaveTargets) {
    return mutation(this.db, 'nutrition', ctx, 'targets.save', input.mutationId, input.mutationId, input, async (tx) => {
      const record = { targets: input.targets, revision: input.revision + 1 };
      const rows =
        input.revision === 0
          ? await tx
              .insert(nutritionTargets)
              .values({ ...record, userSubject: ctx.subject })
              .onConflictDoNothing()
              .returning()
          : await tx
              .update(nutritionTargets)
              .set(record)
              .where(
                and(
                  eq(nutritionTargets.userSubject, ctx.subject),
                  eq(nutritionTargets.revision, input.revision),
                ),
              )
              .returning();
      if (!rows.length) throw conflict();
      return record;
    });
  }
}
