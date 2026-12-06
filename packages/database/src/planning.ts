import { randomUUID } from 'node:crypto';
import { plannerSchemas, type PlannerAction, type GroceryList, type GroceryItem } from '@healthos/contracts';
import {
  DomainError,
  groceries,
  scaleNutrients,
  sumNutrientsStrict,
  type UserContext,
} from '@healthos/domain';
import { and, asc, desc, eq, inArray, isNull, sql } from 'drizzle-orm';
import { mutation, type DB, type Tx } from './mutation.js';
import {
  groceryLists,
  mealPlans,
  pantryInventory,
  plannedMeals,
  planHistory,
  users,
  foodLogs,
} from './schema.js';

const missing = () => new DomainError('Record not found', 'NOT_FOUND');
const conflict = () => new DomainError('This record changed. Refresh before editing.', 'CONFLICT');
type Reader = DB | Tx;
type Command = {
  [K in PlannerAction]: { name: K; input: ReturnType<(typeof plannerSchemas)[K]['parse']> };
}[PlannerAction];
const localDate = (instant: Date, zone: string) =>
  new Intl.DateTimeFormat('en-CA', {
    timeZone: zone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(instant);
export function validateDate(date: Date, zone: string, week: string) {
  const local = localDate(date, zone);
  const offset = (Date.parse(local) - Date.parse(week)) / 86400000;
  if (offset < 0 || offset >= 7) throw new DomainError('Choose a date in this plan week', 'VALIDATION');
}
async function planById(db: Reader, owner: string, id: string) {
  const [plan] = await db
    .select()
    .from(mealPlans)
    .where(and(eq(mealPlans.userSubject, owner), eq(mealPlans.id, id)));
  if (!plan) throw missing();
  return plan;
}
async function mealsFor(db: Reader, owner: string, ids: string[]) {
  return ids.length
    ? db
        .select()
        .from(plannedMeals)
        .where(
          and(
            eq(plannedMeals.userSubject, owner),
            isNull(plannedMeals.removedAt),
            inArray(plannedMeals.mealPlanId, ids),
          ),
        )
        .orderBy(asc(plannedMeals.scheduledAt), asc(plannedMeals.id))
    : [];
}
export async function recordPlan(tx: Tx, owner: string, plan: typeof mealPlans.$inferSelect) {
  const meals = await mealsFor(tx, owner, [plan.id]);
  await tx
    .insert(planHistory)
    .values({ userSubject: owner, planId: plan.id, revision: plan.revision, snapshot: { plan, meals } })
    .onConflictDoNothing();
  if (plan.status === 'published')
    await tx.execute(
      sql`INSERT INTO plan_push_events(id,user_subject,week) VALUES(${randomUUID()},${owner},${plan.weekStartsOn})`,
    );
}
async function getPantry(db: Reader, owner: string) {
  const [record] = await db
    .select({ revision: pantryInventory.revision, items: pantryInventory.items })
    .from(pantryInventory)
    .where(eq(pantryInventory.userSubject, owner));
  return record ?? { revision: 0, items: [] };
}
async function getList(db: Reader, owner: string, id: string) {
  const [list] = await db
    .select()
    .from(groceryLists)
    .where(and(eq(groceryLists.userSubject, owner), eq(groceryLists.id, id)));
  if (!list) throw missing();
  return list;
}
export class PlanningService {
  constructor(private db: DB) {}
  registerDevice(ctx: UserContext, input: { installation: string; platform: string; token: string }) {
    return this.db.transaction(async (tx) => {
      await tx.insert(users).values({ subject: ctx.subject }).onConflictDoNothing();
      const rows = await tx.execute(sql`INSERT INTO push_devices(installation,user_subject,platform,token)
        VALUES(${input.installation},${ctx.subject},${input.platform},${input.token})
        ON CONFLICT(installation) DO UPDATE SET token=excluded.token,platform=excluded.platform,user_subject=excluded.user_subject,enabled=true,updated_at=now()
        WHERE push_devices.user_subject=excluded.user_subject OR push_devices.token=excluded.token RETURNING installation`);
      if (!rows.length) throw conflict();
      return { registered: true };
    });
  }
  async removeDevice(ctx: UserContext, installation: string) {
    await this.db.execute(
      sql`DELETE FROM push_devices WHERE user_subject=${ctx.subject} AND installation=${installation}`,
    );
    return { registered: false };
  }
  run(ctx: UserContext, name: PlannerAction, raw: unknown) {
    const command = { name, input: plannerSchemas[name].parse(raw) } as Command;
    return this.execute(ctx, command);
  }
  async execute(ctx: UserContext, cmd: Command): Promise<object> {
    const owner = ctx.subject;
    switch (cmd.name) {
      case 'get_grocery_list':
        return getList(this.db, owner, cmd.input.id);
      case 'get_pantry_inventory':
        return getPantry(this.db, owner);
      case 'get_plan_revisions':
        return {
          revisions: await this.db
            .select({
              revision: planHistory.revision,
              createdAt: planHistory.createdAt,
              snapshot: planHistory.snapshot,
            })
            .from(planHistory)
            .where(and(eq(planHistory.userSubject, owner), eq(planHistory.planId, cmd.input.id)))
            .orderBy(desc(planHistory.revision)),
        };
      case 'get_weekly_meal_plan':
      case 'get_planned_nutrition_summary':
      case 'get_meal_plan_adherence': {
        const week = cmd.input.weekStartsOn;
        return this.db.transaction(
          async (tx) => {
            const plans = await tx
              .select()
              .from(mealPlans)
              .where(and(eq(mealPlans.userSubject, owner), eq(mealPlans.weekStartsOn, week)))
              .orderBy(asc(mealPlans.createdAt));
            const meals = await mealsFor(
              tx,
              owner,
              plans.map((p) => p.id),
            );
            const active = new Set(plans.filter((p) => p.status === 'published').map((p) => p.id));
            const scheduled = meals.filter((m) => active.has(m.mealPlanId));
            if (cmd.name === 'get_meal_plan_adherence') {
              const eaten = scheduled.filter((m) => m.status === 'consumed').length;
              return {
                eaten,
                scheduled: scheduled.length,
                percent: scheduled.length ? (100 * eaten) / scheduled.length : null,
              };
            }
            if (cmd.name === 'get_planned_nutrition_summary') {
              const days = Array.from({ length: 7 }, (_, n) =>
                new Date(Date.parse(week) + n * 86400000).toISOString().slice(0, 10),
              );
              return {
                days: days.map((date) => ({
                  date,
                  nutrients: sumNutrientsStrict(
                    scheduled
                      .filter((m) => localDate(m.scheduledAt, m.timeZone) === date)
                      .map((m) => m.nutrients),
                  ),
                })),
                weeklyDailyAverage: scaleNutrients(
                  sumNutrientsStrict(scheduled.map((m) => m.nutrients)),
                  1 / 7,
                ),
              };
            }
            const lists = await tx
              .select()
              .from(groceryLists)
              .where(and(eq(groceryLists.userSubject, owner), eq(groceryLists.week, week)))
              .orderBy(asc(groceryLists.id));
            return { plans, meals, lists, pantry: await getPantry(tx, owner) };
          },
          { isolationLevel: 'repeatable read', accessMode: 'read only' },
        );
      }
    }
    const { id, mutationId } = cmd.input;
    return mutation(
      this.db,
      'planner',
      ctx,
      cmd.name,
      mutationId,
      id,
      cmd.input,
      async (tx): Promise<object> => {
        switch (cmd.name) {
          case 'undo_planned_consumption': {
            const [meal] = await tx
              .select()
              .from(plannedMeals)
              .where(and(eq(plannedMeals.id, id), eq(plannedMeals.userSubject, owner)))
              .for('update');
            if (!meal) throw missing();
            if (meal.status !== 'consumed' || meal.revision !== cmd.input.revision) throw conflict();
            const [entry] = await tx
              .update(foodLogs)
              .set({ voidedAt: new Date() })
              .where(
                and(
                  eq(foodLogs.userSubject, owner),
                  eq(foodLogs.plannedMealId, id),
                  isNull(foodLogs.voidedAt),
                ),
              )
              .returning({ id: foodLogs.id });
            if (!entry) throw conflict();
            await tx
              .update(plannedMeals)
              .set({ status: 'planned', revision: meal.revision + 1, updatedAt: new Date() })
              .where(and(eq(plannedMeals.id, id), eq(plannedMeals.userSubject, owner)));
            const parent = await planById(tx, owner, meal.mealPlanId);
            await tx.execute(
              sql`INSERT INTO plan_push_events(id,user_subject,week) VALUES(${randomUUID()},${owner},${parent.weekStartsOn})`,
            );
            return { voidedLogId: entry.id };
          }
          case 'update_pantry_inventory': {
            const current = await getPantry(tx, owner);
            if (current.revision !== cmd.input.revision) throw conflict();
            const data = { items: cmd.input.items, revision: current.revision + 1 };
            await tx
              .insert(pantryInventory)
              .values({ ...data, userSubject: owner })
              .onConflictDoUpdate({ target: pantryInventory.userSubject, set: data });
            return data;
          }
          case 'generate_grocery_list':
          case 'create_grocery_list': {
            let document: GroceryList;
            if (cmd.name === 'create_grocery_list') document = cmd.input.list;
            else {
              const spec = cmd.input;
              const plans = await Promise.all(spec.planIds.map((pid) => planById(tx, owner, pid)));
              const meals = await mealsFor(tx, owner, spec.planIds);
              const pantry = spec.deductPantry ? (await getPantry(tx, owner)).items : [];
              const week = plans[0]!.weekStartsOn;
              const items = groceries(
                meals.filter((m) => m.status !== 'skipped').map((m) => m.details),
                pantry,
                spec.confirmedPantryIds,
                localDate(new Date(), plans[0]!.timeZone),
                spec.round,
              );
              const previous = await tx
                .select({ doc: groceryLists.document })
                .from(groceryLists)
                .where(eq(groceryLists.userSubject, owner));
              const staples = new Map<string, GroceryItem>();
              for (const list of previous)
                for (const i of list.doc.items)
                  if (i.staple)
                    staples.set(i.name.toLowerCase() + '|' + i.unit, {
                      ...i,
                      id: randomUUID(),
                      purchased: false,
                    });
              document = { title: spec.title, weekStartsOn: week, items: [...items, ...staples.values()] };
            }
            const [list] = await tx
              .insert(groceryLists)
              .values({ id, userSubject: owner, revision: 1, week: document.weekStartsOn, document })
              .onConflictDoNothing()
              .returning();
            if (!list) throw conflict();
            return list;
          }
          case 'update_grocery_list': {
            const list = await getList(tx, owner, id);
            if (list.revision !== cmd.input.revision) throw conflict();
            const [saved] = await tx.update(groceryLists)
              .set({ revision: list.revision + 1, document: { ...list.document, items: cmd.input.items } })
              .where(and(eq(groceryLists.userSubject, owner), eq(groceryLists.id, id))).returning();
            return saved!;
          }
          case 'add_grocery_item':
          case 'update_grocery_item':
          case 'remove_grocery_item':
          case 'mark_grocery_item_purchased': {
            const list = await getList(tx, owner, id);
            if (list.revision !== cmd.input.revision) throw conflict();
            const itemId = 'item' in cmd.input ? cmd.input.item.id : cmd.input.itemId;
            const items = [...list.document.items];
            const index = items.findIndex((i) => i.id === itemId);
            if (cmd.name === 'add_grocery_item') {
              if (index !== -1) throw conflict();
              items.push(cmd.input.item);
            } else {
              if (index === -1) throw missing();
              if (cmd.name === 'remove_grocery_item') items.splice(index, 1);
              else if (cmd.name === 'update_grocery_item') items[index] = cmd.input.item;
              else items[index] = { ...items[index]!, purchased: cmd.input.purchased };
            }
            const [saved] = await tx
              .update(groceryLists)
              .set({ revision: list.revision + 1, document: { ...list.document, items } })
              .where(and(eq(groceryLists.userSubject, owner), eq(groceryLists.id, id)))
              .returning();
            return saved!;
          }
          case 'replace_future_meal_plan': {
            const draft = await planById(tx, owner, id),
              previous = await planById(tx, owner, cmd.input.previousPlanId);
            if (
              draft.status !== 'draft' ||
              previous.status !== 'published' ||
              draft.weekStartsOn !== previous.weekStartsOn ||
              draft.revision !== cmd.input.revision ||
              previous.revision !== cmd.input.previousRevision
            )
              throw conflict();
            const cutoff = cmd.input.from;
            const now = new Date();
            const dates = await mealsFor(tx, owner, [draft.id]);
            if (
              !dates.length ||
              cutoff < localDate(now, previous.timeZone) ||
              dates.some((m) => m.scheduledAt < now || localDate(m.scheduledAt, previous.timeZone) < cutoff)
            )
              throw new DomainError(
                'The replacement must contain only meals on or after the future cutoff',
                'VALIDATION',
              );
            await tx
              .update(plannedMeals)
              .set({
                removedAt: new Date(),
                updatedAt: new Date(),
                revision: sql`${plannedMeals.revision}+1`,
              })
              .where(
                and(
                  eq(plannedMeals.userSubject, owner),
                  eq(plannedMeals.mealPlanId, previous.id),
                  eq(plannedMeals.status, 'planned'),
                  sql`${plannedMeals.scheduledAt} >= ${now.toISOString()}::timestamptz`,
                  sql`${plannedMeals.scheduledAt} >= (${cutoff}::date::timestamp AT TIME ZONE ${previous.timeZone})`,
                  isNull(plannedMeals.removedAt),
                ),
              );
            const remaining = await mealsFor(tx, owner, [previous.id]);
            const [prior] = await tx
              .update(mealPlans)
              .set({
                status: remaining.length ? 'published' : 'archived',
                revision: previous.revision + 1,
                updatedAt: new Date(),
              })
              .where(and(eq(mealPlans.userSubject, owner), eq(mealPlans.id, previous.id)))
              .returning();
            const [published] = await tx
              .update(mealPlans)
              .set({ status: 'published', revision: draft.revision + 1, updatedAt: new Date() })
              .where(and(eq(mealPlans.userSubject, owner), eq(mealPlans.id, id)))
              .returning();
            await recordPlan(tx, owner, prior!);
            await recordPlan(tx, owner, published!);
            return { plan: published, previous: prior };
          }
          case 'copy_weekly_meal_plan': {
            const source = await planById(tx, owner, id);
            const input = cmd.input;
            if (source.revision !== input.revision) throw conflict();
            const [plan] = await tx
              .insert(mealPlans)
              .values({
                id: input.newPlanId,
                userSubject: owner,
                timeZone: source.timeZone,
                title: input.title,
                weekStartsOn: input.weekStartsOn,
                status: 'draft',
              })
              .onConflictDoNothing()
              .returning();
            if (!plan) throw conflict();
            for (const meal of await mealsFor(tx, owner, [id])) {
              await tx
                .insert(plannedMeals)
                .values({
                  ...meal,
                  id: randomUUID(),
                  mealPlanId: plan.id,
                  status: 'planned',
                  revision: 1,
                  createdAt: new Date(),
                  updatedAt: new Date(),
                  scheduledAt: sql`((${meal.scheduledAt.toISOString()}::timestamptz AT TIME ZONE ${meal.timeZone}) + (${plan.weekStartsOn}::date - ${source.weekStartsOn}::date) * interval '1 day') AT TIME ZONE ${meal.timeZone}`,
                });
            }
            await recordPlan(tx, owner, plan);
            return { plan };
          }
          default: {
            const planOperation = cmd.name === 'add_planned_meal' || cmd.name === 'publish_meal_plan';
            const [meal] = planOperation
              ? []
              : await tx
                  .select()
                  .from(plannedMeals)
                  .where(
                    and(
                      eq(plannedMeals.userSubject, owner),
                      eq(plannedMeals.id, id),
                      isNull(plannedMeals.removedAt),
                    ),
                  )
                  .for('update');
            if (!planOperation && !meal) throw missing();
            const plan = await planById(tx, owner, meal?.mealPlanId ?? id);
            if ((meal?.revision ?? plan.revision) !== cmd.input.revision || plan.status === 'archived')
              throw conflict();
            if (
              meal &&
              (meal.status !== 'planned' ||
                localDate(meal.scheduledAt, meal.timeZone) < localDate(new Date(), meal.timeZone))
            )
              throw new DomainError('Past and completed meals are read-only', 'CONFLICT');
            const where = and(eq(plannedMeals.userSubject, owner), eq(plannedMeals.id, id));
            if (
              cmd.name === 'add_planned_meal' ||
              cmd.name === 'update_planned_meal' ||
              cmd.name === 'replace_planned_meal'
            ) {
              const { id: mealId, ...value } = cmd.input.meal;
              const data = {
                ...value,
                scheduledAt: new Date(value.scheduledAt),
                details: value.details ?? null,
              };
              validateDate(data.scheduledAt, plan.timeZone, plan.weekStartsOn);
              if (cmd.name === 'add_planned_meal') {
                const saved = await tx
                  .insert(plannedMeals)
                  .values({ ...data, id: mealId ?? randomUUID(), mealPlanId: id, userSubject: owner })
                  .onConflictDoNothing()
                  .returning({ id: plannedMeals.id });
                if (!saved.length) throw conflict();
              } else
                await tx
                  .update(plannedMeals)
                  .set({ ...data, revision: meal!.revision + 1, updatedAt: new Date() })
                  .where(where);
            } else if (cmd.name === 'reschedule_planned_meal') {
              const date = new Date(cmd.input.scheduledAt);
              validateDate(date, plan.timeZone, plan.weekStartsOn);
              await tx
                .update(plannedMeals)
                .set({
                  scheduledAt: date,
                  timeZone: cmd.input.timeZone,
                  revision: meal!.revision + 1,
                  updatedAt: new Date(),
                })
                .where(where);
            } else if (cmd.name === 'skip_planned_meal')
              await tx
                .update(plannedMeals)
                .set({ status: 'skipped', revision: meal!.revision + 1, updatedAt: new Date() })
                .where(where);
            else if (cmd.name === 'remove_planned_meal')
              await tx
                .update(plannedMeals)
                .set({
                  removedAt: new Date(),
                  updatedAt: new Date(),
                  revision: sql`${plannedMeals.revision}+1`,
                })
                .where(where);
            const [updated] = await tx
              .update(mealPlans)
              .set({
                status: cmd.name === 'publish_meal_plan' ? 'published' : plan.status,
                revision: plan.revision + 1,
                updatedAt: new Date(),
              })
              .where(and(eq(mealPlans.userSubject, owner), eq(mealPlans.id, plan.id)))
              .returning();
            await recordPlan(tx, owner, updated!);
            return { plan: updated };
          }
        }
      },
    );
  }
}
