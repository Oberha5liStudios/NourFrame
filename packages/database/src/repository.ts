import { recordPlan, validateDate } from './planning.js';
import { randomUUID } from 'node:crypto';
import type { CreateMealPlanInput, LogWeighInInput, Nutrients } from '@healthos/contracts';
import { DomainError, scaleNutrients, type FoodLogRecord, type HealthRepository, type PlannedMealRecord, type UserContext } from '@healthos/domain';
import { and, asc, eq, gte, lte, isNull, sql } from 'drizzle-orm';
import { drizzle } from 'drizzle-orm/postgres-js';
import postgres from 'postgres';
import { auditLogs, foodLogs, idempotencyRecords, mealPlans, plannedMeals, users, weighIns } from './schema.js';

export function createDatabase(url: string) {
  const client = postgres(url, { max: 10, prepare: false });
  return { db: drizzle(client), close: () => client.end() };
}

type Database = ReturnType<typeof createDatabase>['db'];

export class PostgresHealthRepository implements HealthRepository {
  constructor(private readonly db: Database) {}

  async createMealPlan(ctx: UserContext, input: CreateMealPlanInput) {
    return this.db.transaction(async (tx) => {
      await ensureUser(tx, ctx.subject);
      const receipt = await lockReceipt(tx,ctx.subject,'createMealPlan',input.idempotencyKey);
      if(receipt) return receipt as {plan: ReturnType<typeof mapPlan>, meals: PlannedMealRecord[]};
      for(const meal of input.meals)validateDate(new Date(meal.scheduledAt),input.timeZone,input.weekStartsOn);
      const [plan] = await tx.insert(mealPlans).values({
        id: input.id!, userSubject: ctx.subject, weekStartsOn: input.weekStartsOn,
        timeZone: input.timeZone, title: input.title, status: input.publish ? 'published' : 'draft',
      }).onConflictDoNothing().returning();
      if (!plan) throw new DomainError('Plan ID is already in use','CONFLICT');
      const rows = await tx.insert(plannedMeals).values(input.meals.map((meal) => ({
        id: meal.id!, mealPlanId: plan.id, userSubject: ctx.subject,
        scheduledAt: new Date(meal.scheduledAt), timeZone: meal.timeZone, category: meal.category,
        name: meal.name, portionDescription: meal.portionDescription, nutrients: meal.nutrients, details:meal.details,
      }))).onConflictDoNothing().returning();
      if(rows.length!==input.meals.length)throw new DomainError('Meal ID is already in use','CONFLICT');
      await tx.insert(auditLogs).values({ id: randomUUID(), userSubject: ctx.subject, requestId: ctx.requestId,
        action: 'meal_plan.created', entityType: 'meal_plan', entityId: plan.id,
        summary: { title: plan.title, mealCount: rows.length, status: plan.status } });
      await recordPlan(tx,ctx.subject,plan);
      const result={ plan: mapPlan(plan), meals: rows.map(mapMeal) };
      await tx.insert(idempotencyRecords).values({userSubject:ctx.subject,operation:'createMealPlan',key:input.idempotencyKey,response:result});
      return result;
    });
  }

  async findIdempotentResult<T>(ctx: UserContext, key: string, operation: string): Promise<T | null> {
    const [row] = await this.db.select({ response: idempotencyRecords.response }).from(idempotencyRecords)
      .where(and(eq(idempotencyRecords.userSubject, ctx.subject), eq(idempotencyRecords.key, key), eq(idempotencyRecords.operation, operation))).limit(1);
    return (row?.response as T | undefined) ?? null;
  }

  async storeIdempotentResult<T>(ctx: UserContext, key: string, operation: string, result: T): Promise<void> {
    await ensureUser(this.db, ctx.subject);
    await this.db.insert(idempotencyRecords).values({ userSubject: ctx.subject, key, operation, response: result as object }).onConflictDoNothing();
  }

  async listMealsForLocalDate(ctx: UserContext, date: string, timeZone: string): Promise<PlannedMealRecord[]> {
    const rows = await this.db.select({meal:plannedMeals}).from(plannedMeals).innerJoin(mealPlans,eq(mealPlans.id,plannedMeals.mealPlanId))
      .where(and(isNull(plannedMeals.removedAt),eq(mealPlans.status,'published'),eq(mealPlans.userSubject,ctx.subject),eq(plannedMeals.userSubject, ctx.subject), sql`${plannedMeals.scheduledAt} >= (${date}::date::timestamp AT TIME ZONE ${timeZone}) AND ${plannedMeals.scheduledAt} < ((${date}::date + 1)::timestamp AT TIME ZONE ${timeZone})`))
      .orderBy(asc(plannedMeals.scheduledAt));
    return rows.map(r=>mapMeal(r.meal));
  }

  async consumePlannedMeal(ctx: UserContext, input: { key: string; plannedMealId: string; consumedAt: string; servings: number; note: string | null; expectedRevision: number }) {
    return this.db.transaction(async (tx) => {
      const receipt=await lockReceipt(tx,ctx.subject,'consumePlannedMeal',input.key);
      if(receipt) return receipt as {meal: PlannedMealRecord, log: ReturnType<typeof mapLog>};
      const [meal] = await tx.select().from(plannedMeals)
        .where(and(eq(plannedMeals.id, input.plannedMealId), isNull(plannedMeals.removedAt), eq(plannedMeals.userSubject, ctx.subject))).for('update').limit(1);
      if (!meal) throw new DomainError('Planned meal not found', 'NOT_FOUND');
      const [parent]=await tx.select({status:mealPlans.status,week:mealPlans.weekStartsOn}).from(mealPlans).where(and(eq(mealPlans.id,meal.mealPlanId),eq(mealPlans.userSubject,ctx.subject)));
      if(parent?.status!=='published'||meal.status==='skipped') throw new DomainError('Only scheduled published meals can be logged','CONFLICT');
      if (meal.status === 'consumed') throw new DomainError('Planned meal is already consumed', 'CONFLICT');
      if (meal.revision !== input.expectedRevision) throw new DomainError('Planned meal has changed; refresh before consuming it', 'CONFLICT');
      const nutrientsSnapshot = scaleNutrients(meal.nutrients, input.servings);
      const [updated] = await tx.update(plannedMeals).set({ status: 'consumed', revision: meal.revision + 1, updatedAt: new Date() })
        .where(and(eq(plannedMeals.id, meal.id), eq(plannedMeals.userSubject, ctx.subject), eq(plannedMeals.revision, input.expectedRevision))).returning();
      if (!updated) throw new DomainError('Concurrent meal update detected', 'CONFLICT');
      const [log] = await tx.insert(foodLogs).values({
        id: randomUUID(), userSubject: ctx.subject, plannedMealId: meal.id, consumedAt: new Date(input.consumedAt),
        nameSnapshot: meal.name, portionSnapshot: meal.portionDescription, mealOrigin:meal.details?.restaurant?'restaurant':null,nutrientsSnapshot,
        servings: input.servings.toString(), note: input.note,
      }).returning();
      if (!log) throw new Error('Food log insert returned no row');
      await tx.insert(auditLogs).values({ id: randomUUID(), userSubject: ctx.subject, requestId: ctx.requestId,
        action: 'planned_meal.consumed', entityType: 'planned_meal', entityId: meal.id,
        summary: { foodLogId: log.id, servings: input.servings } });
      await tx.execute(sql`INSERT INTO plan_push_events(id,user_subject,week) VALUES(${randomUUID()},${ctx.subject},${parent.week})`);
      const result={ meal: mapMeal(updated), log: mapLog(log) };
      await tx.insert(idempotencyRecords).values({userSubject:ctx.subject,operation:'consumePlannedMeal',key:input.key,response:result});
      return result;
    });
  }

  async listFoodLogs(ctx: UserContext, from: string, to: string) {
    const rows = await this.db.select().from(foodLogs).where(and(
      eq(foodLogs.userSubject, ctx.subject), isNull(foodLogs.voidedAt), gte(foodLogs.consumedAt, new Date(`${from}T00:00:00.000Z`)), lte(foodLogs.consumedAt, new Date(`${to}T23:59:59.999Z`)),
    )).orderBy(asc(foodLogs.consumedAt));
    return rows.map(mapLog);
  }

  async createWeighIn(ctx: UserContext, input: LogWeighInInput) {
    return this.db.transaction(async tx=>{
      await ensureUser(tx,ctx.subject);
      const receipt=await lockReceipt(tx,ctx.subject,'logWeighIn',input.idempotencyKey);
      if(receipt)return receipt as import('@healthos/domain').WeighInRecord;
      const [row]=await tx.insert(weighIns).values({id:input.id!,userSubject:ctx.subject,measuredAt:new Date(input.measuredAt),kilograms:String(input.kilograms),note:input.note??null}).onConflictDoNothing().returning();
      if(!row)throw new DomainError('Measurement ID already exists','CONFLICT');
      await tx.insert(auditLogs).values({ id: randomUUID(), userSubject: ctx.subject, requestId: ctx.requestId,
        action: 'weigh_in.logged', entityType: 'weigh_in', entityId: row.id, summary: {} });
      const result={...row,measuredAt:row.measuredAt.toISOString(),kilograms:Number(row.kilograms),createdAt:row.createdAt.toISOString()};
      await tx.insert(idempotencyRecords).values({userSubject:ctx.subject,operation:'logWeighIn',key:input.idempotencyKey,response:result});
      return result;
    });
  }

  async listWeighIns(ctx: UserContext, from: string, to: string) {
    const rows = await this.db.select().from(weighIns).where(and(eq(weighIns.userSubject, ctx.subject),
      gte(weighIns.measuredAt, new Date(`${from}T00:00:00.000Z`)), lte(weighIns.measuredAt, new Date(`${to}T23:59:59.999Z`))))
      .orderBy(asc(weighIns.measuredAt));
    return rows.map((row) => ({ ...row, measuredAt: row.measuredAt.toISOString(), kilograms: Number(row.kilograms), createdAt: row.createdAt.toISOString() }));
  }
}

async function ensureUser(db: Database | Parameters<Parameters<Database['transaction']>[0]>[0], subject: string) {
  await db.insert(users).values({ subject }).onConflictDoNothing();
}

function mapPlan(row: typeof mealPlans.$inferSelect) {
  return { ...row, status: row.status as 'draft' | 'published', createdAt: row.createdAt.toISOString() };
}

function mapMeal(row: typeof plannedMeals.$inferSelect): PlannedMealRecord {
  return { ...row, scheduledAt: row.scheduledAt.toISOString(), status: row.status as PlannedMealRecord['status'] };
}

function mapLog(row: typeof foodLogs.$inferSelect) {
  return { ...row, consumedAt: row.consumedAt.toISOString(), servings: Number(row.servings), createdAt: row.createdAt.toISOString(), nutrientsSnapshot: row.nutrientsSnapshot as Nutrients };
}


async function lockReceipt(tx:Parameters<Parameters<Database['transaction']>[0]>[0],owner:string,operation:string,key:string) {
  await tx.select({subject:users.subject}).from(users).where(eq(users.subject,owner)).for('update');
  const [r]=await tx.select().from(idempotencyRecords).where(and(eq(idempotencyRecords.userSubject,owner),eq(idempotencyRecords.operation,operation),eq(idempotencyRecords.key,key)));
  return r?.response;
}
