import { mutation, type Tx } from './mutation.js';
import type { DiaryCorrection, DiaryInput, LibraryQuery, SaveFood, SaveTargets } from '@healthos/contracts';
import {
  DomainError,
  prepareFood,
  scaleNutrients,
  servingFactor,
  sumNutrientsStrict,
  type UserContext,
} from '@healthos/domain';
import { and, asc, desc, eq, gt, isNull, sql } from 'drizzle-orm';
import type { createDatabase } from './repository.js';
import { foodLogs, libraryFoods, nutritionTargets, plannedMeals, mealPlans, progressEntries } from './schema.js';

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
  correctDiary(ctx: UserContext, input: DiaryCorrection) {
    return mutation(this.db, 'nutrition', ctx, 'diary.correct', input.mutationId, input.id, input, async tx => {
      const owned = and(eq(foodLogs.id, input.id), eq(foodLogs.userSubject, ctx.subject));
      const [original] = await tx.select().from(foodLogs).where(owned).for('update');
      if (!original) throw new DomainError('Diary entry not found.', 'NOT_FOUND');
      if (original.voidedAt) throw conflict();
      await tx.update(foodLogs).set({ voidedAt: new Date() }).where(owned);
      const edit = input.replacement;
      if (edit) {
        const inserted = await tx.insert(foodLogs).values({
          id: input.mutationId, userSubject: ctx.subject, plannedMealId: original.plannedMealId,
          consumedAt: new Date(edit.consumedAt), nameSnapshot: edit.food.name, portionSnapshot: edit.food.portion,
          nutrientsSnapshot: scaleNutrients(edit.food.nutrients, edit.servings), servings: String(edit.servings),
          note: edit.note, sourceSnapshot: edit.food, mealOrigin: original.mealOrigin,
        }).onConflictDoNothing().returning({ id: foodLogs.id });
        if (!inserted.length) throw conflict();
      } else if (original.plannedMealId) {
        // Removing consumption makes the scheduled meal available to log again.
        const [meal] = await tx.update(plannedMeals).set({
          status: 'planned', revision: sql`${plannedMeals.revision} + 1`, updatedAt: new Date(),
        }).where(and(eq(plannedMeals.id, original.plannedMealId), eq(plannedMeals.userSubject, ctx.subject),
          eq(plannedMeals.status, 'consumed'), isNull(plannedMeals.removedAt))).returning();
        if (meal) {
          const [plan] = await tx.select({ week: mealPlans.weekStartsOn }).from(mealPlans)
            .where(and(eq(mealPlans.id, meal.mealPlanId), eq(mealPlans.userSubject, ctx.subject)));
          if (plan) await tx.execute(sql`INSERT INTO plan_push_events(id,user_subject,week)
            VALUES(gen_random_uuid(),${ctx.subject},${plan.week})`);
        }
      }
      return { voidedLogId: input.id, replacementId: edit ? input.mutationId : null };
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
  async targets(ctx: UserContext, reader: DB | Tx = this.db) {
    const [row] = await reader
      .select({ targets: nutritionTargets.targets, revision: nutritionTargets.revision })
      .from(nutritionTargets)
      .where(eq(nutritionTargets.userSubject, ctx.subject));
    return row ?? { targets: null, revision: 0 };
  }
  async targetsWithProposals(ctx: UserContext) {
    return this.db.transaction(async tx => {
      const current = await this.targets(ctx, tx);
      const pendingProposals = await tx
        .select({ id: progressEntries.id, revision: progressEntries.revision, date: progressEntries.day, value: progressEntries.value })
        .from(progressEntries).where(and(eq(progressEntries.userSubject, ctx.subject), eq(progressEntries.kind, 'proposal'),
          sql`${progressEntries.value}->>'status' = 'pending'`))
        .orderBy(desc(progressEntries.recordedAt), desc(progressEntries.id));
      return { ...current, pendingProposals };
    }, { isolationLevel: 'repeatable read', accessMode: 'read only' });
  }
  setTargets(ctx: UserContext, input: SaveTargets) {
    return mutation(this.db, 'nutrition', ctx, 'targets.save', input.mutationId, input.mutationId, input, async (tx) => {
      return writeTargetRevision(tx, ctx.subject, input.revision, input.targets);
    });
  }
}

export async function writeTargetRevision(tx: Tx, owner: string, revision: number, targets: SaveTargets['targets']) {
  const record = { targets, revision: revision + 1 };
  const rows = revision === 0
    ? await tx.insert(nutritionTargets).values({ ...record, userSubject: owner }).onConflictDoNothing().returning()
    : await tx.update(nutritionTargets).set(record)
        .where(and(eq(nutritionTargets.userSubject, owner), eq(nutritionTargets.revision, revision))).returning();
  if (!rows.length) throw conflict();
  return record;
}
