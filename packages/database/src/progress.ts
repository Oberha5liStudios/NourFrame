import { and, desc, eq, isNull, lte, sql } from 'drizzle-orm';
import {
  progressSchemas,
  progressQuery,
  proposedTargets, targetProposalValue, targetsSchema,
  personalProgressActions,
  attachmentSchema,
  type Attachment,
  type ProgressAction,
  type Goal,
  type CheckIn,
  type Nutrients,
} from '@healthos/contracts';
import {
  DomainError,
  adherence,
  energyEstimate,
  localDate,
  offsetDay,
  sumNutrientsStrict,
  weightStats,
  type IntakeDay,
  type UserContext,
} from '@healthos/domain';
import { writeTargetRevision } from './nutrition.js';
import { mutation, type DB, type Tx } from './mutation.js';
import {
  progressEntries as records,
  users,
  weighIns,
  foodLogs,
  plannedMeals,
  mealPlans,
  targetHistory,
  nutritionTargets,
} from './schema.js';
const kinds = {
  log_body_composition: 'composition',
  log_body_measurement: 'measurement',
  create_weekly_check_in: 'checkin',
  save_coaching_review: 'review',
  propose_nutrition_target_update: 'proposal',
  save_progress_goal: 'goal',
  set_diary_completeness: 'day',
} as const;
const conflict = () => new DomainError('This record changed. Refresh and try again.', 'CONFLICT');
const owned = (owner: string, id: string) => and(eq(records.userSubject, owner), eq(records.id, id));
function mobile(ctx: UserContext) {
  if (ctx.clientId !== 'healthos-mobile')
    throw new DomainError('This action requires confirmation in the mobile app.', 'FORBIDDEN');
}
async function snapshot(tx: Tx, owner: string, date: string, zone: string, days: number) {
  const start = offsetDay(date, 1 - Math.max(days, 56));
  const from = sql`(${start}::date::timestamp AT TIME ZONE ${zone})`,
    end = sql`((${date}::date+1)::timestamp AT TIME ZONE ${zone})`;
  const entries = await tx
    .select({
      recordedAt:records.recordedAt,
      id: records.id,
      kind: records.kind,
      date: records.day,
      revision: records.revision,
      value: records.value,
    })
    .from(records)
    .where(and(eq(records.userSubject, owner), lte(records.day, date)))
    .orderBy(desc(records.day), desc(records.recordedAt), desc(records.id));
  const weights = (
    await tx
      .select({
        id: weighIns.id,
        measuredAt: weighIns.measuredAt,
        kilograms: weighIns.kilograms,
        revision: weighIns.revision,
        note: weighIns.note,
      })
      .from(weighIns)
      .where(
        and(
          eq(weighIns.userSubject, owner),
          sql`${weighIns.measuredAt}<${end} AND ${weighIns.measuredAt}<=now()`,
        ),
      )
      .orderBy(weighIns.measuredAt)
  ).map((r) => ({
    ...r,
    measuredAt: r.measuredAt.toISOString(),
    date: localDate(r.measuredAt, zone),
    kilograms: Number(r.kilograms),
  }));
  const history = await tx
    .select({
      revision: targetHistory.revision,
      effectiveAt: targetHistory.effectiveAt,
      targets: targetHistory.targets,
    })
    .from(targetHistory)
    .where(and(eq(targetHistory.userSubject, owner), sql`${targetHistory.effectiveAt}<${end}`))
    .orderBy(desc(targetHistory.revision));
  const logs = await tx
    .select({ instant: foodLogs.consumedAt, n: foodLogs.nutrientsSnapshot, origin: foodLogs.mealOrigin })
    .from(foodLogs)
    .where(
      and(
        eq(foodLogs.userSubject, owner),
        isNull(foodLogs.voidedAt),
        sql`${foodLogs.consumedAt}>=${from} AND ${foodLogs.consumedAt}<${end} AND ${foodLogs.consumedAt}<=now()`,
      ),
    );
  const plans = await tx
    .select({ instant: plannedMeals.scheduledAt })
    .from(plannedMeals)
    .innerJoin(mealPlans, eq(plannedMeals.mealPlanId, mealPlans.id))
    .where(
      and(
        eq(plannedMeals.userSubject, owner),
        eq(mealPlans.userSubject, owner),
        eq(mealPlans.status, 'published'),
        isNull(plannedMeals.removedAt),
        sql`${plannedMeals.scheduledAt}>=${from} AND ${plannedMeals.scheduledAt}<${end}`,
      ),
    );
  const foods = new Map<string, Nutrients[]>(),
    counts = new Map<string, number>();
  const origins = new Map<string, { home: number; restaurant: number }>();
  for (const r of logs) {
    const d = localDate(r.instant, zone),
      group = foods.get(d) ?? [];
    const o = origins.get(d) ?? { home: 0, restaurant: 0 };
    if (r.origin === 'restaurant' || r.origin === 'home') o[r.origin]++;
    origins.set(d, o);
    group.push(r.n);
    foods.set(d, group);
  }
  for (const r of plans) {
    const d = localDate(r.instant, zone);
    counts.set(d, (counts.get(d) ?? 0) + 1);
  }
  const byKind = (kind: string) => entries.filter((e) => e.kind === kind);
  const goals = byKind('goal'),
    marks = new Map(byKind('day').map((e) => [e.date, e.value]));
  const timeline = history.map((h) => ({
    ...h,
    date: localDate(h.effectiveAt, zone),
  }));
  const daily: IntakeDay[] = [];
  for (let d = start; d <= date; d = offsetDay(d, 1)) {
    const food = foods.get(d) ?? [],
      mark = marks.get(d),
      goal = goals.find((e) => e.date <= d)?.value as Goal | undefined,
      target = timeline.find((h) => h.date <= d)?.targets;
    const override =
      mark?.dayType === 'training'
        ? goal?.trainingCalories
        : mark?.dayType === 'rest'
          ? goal?.restCalories
          : undefined;
    daily.push({
      date: d,
      complete: mark?.complete === true,
      nutrients: food.length || mark?.complete ? sumNutrientsStrict(food) : {},
      target: override ?? target?.caloriesKcal ?? null,
      proteinTarget: target?.proteinGrams ?? null,
      ...origins.get(d),
      planned: counts.get(d) ?? 0,
      consumed: food.length,
    });
  }
  const goal = goals[0]?.value as Goal | undefined,
    checkins = byKind('checkin'),
    composition = byKind('composition');
  const rmr = composition.find((e) => typeof e.value.measuredRmr === 'number')?.value.measuredRmr as
    number | undefined;
  const weight = weightStats(weights, date, goal),
    week = adherence(daily, date, 7),
    month = adherence(daily, date, 30);
  const energy = energyEstimate(
    daily,
    weights,
    date,
    goal,
    rmr,
    checkins[0]?.value as CheckIn | undefined,
    history[0]?.targets.caloriesKcal ?? undefined,
    checkins[1]?.value as CheckIn | undefined,
  );
  return {
    date,
    entries,
    weights,
    history: timeline,
    daily,
    weight,
    week,
    month,
    energy,
    goal,
    checkins,
    composition,
  };
}
export class ProgressService {
  constructor(private db: DB) {}
  async userProfile(ctx: UserContext) {
    return this.db.transaction(async tx => {
      const [account] = await tx.select({ createdAt: users.createdAt }).from(users).where(eq(users.subject, ctx.subject));
      const weight = (latest: boolean) => tx
        .select({ kilograms: weighIns.kilograms, measuredAt: weighIns.measuredAt })
        .from(weighIns).where(and(eq(weighIns.userSubject, ctx.subject), lte(weighIns.measuredAt, new Date())))
        .orderBy(latest ? desc(weighIns.measuredAt) : weighIns.measuredAt, latest ? desc(weighIns.id) : weighIns.id).limit(1)
        .then(([row]) => row ? { ...row, kilograms: Number(row.kilograms) } : null);
      const latestEntry = (kind: string) => tx.select({ date: records.day, value: records.value })
        .from(records).where(and(eq(records.userSubject, ctx.subject), eq(records.kind, kind),
          lte(records.day, localDate(new Date(), 'UTC'))))
        .orderBy(desc(records.day), desc(records.recordedAt), desc(records.id)).limit(1)
        .then(([row]) => row ?? null);
      return {
        displayName: ctx.displayName ?? null, createdAt: account?.createdAt ?? null,
        baseline: { firstWeighIn: await weight(false), latestWeighIn: await weight(true),
          goal: await latestEntry('goal'), bodyComposition: await latestEntry('composition') },
      };
    }, { isolationLevel: 'repeatable read', accessMode: 'read only' });
  }
  async weeklySummary(ctx: UserContext, raw: unknown) {
    const { date, timeZone } = progressQuery.parse(raw);
    const s = await this.db.transaction(tx => snapshot(tx, ctx.subject, date, timeZone, 7),
      { isolationLevel: 'repeatable read', accessMode: 'read only' });
    const start = offsetDay(date, -6);
    return {
      from: start, date, timeZone, week: s.week, daily: s.daily.slice(-7),
      weight: { ...s.weight, points: s.weight.points.filter(point => point.date >= start) },
      targets: s.history[0]?.targets ?? null, goal: s.goal ?? null,
    };
  }
  async run(ctx: UserContext, name: ProgressAction, raw: unknown) {
    if (name.startsWith('get_')) {
      const q = progressQuery.parse(raw);
      const s = await this.db.transaction((tx) => snapshot(tx, ctx.subject, q.date, q.timeZone, q.days), {
        isolationLevel: 'repeatable read',
        accessMode: 'read only',
      });
      switch (name) {
        case 'get_progress_summary':
          return s;
        case 'get_weight_trends':
          return {
            ...s.weight,
            points: s.weight.points.filter((w) => w.date >= offsetDay(q.date, 1 - q.days)),
            measurements: s.weights.filter((w) => w.date >= offsetDay(q.date, 1 - q.days)),
          };
        case 'get_adherence_summary':
          return {
            week: s.week,
            month: s.month,
            daily: s.daily.filter((d) => d.date >= offsetDay(q.date, 1 - q.days)),
          };
        case 'get_estimated_energy_expenditure':
          return s.energy;
        case 'get_weekly_check_in':
          return {
            week: s.week,
            weight: s.weight,
            entries: s.checkins.filter((e) => e.date >= offsetDay(q.date, -6)),
          };
        case 'get_goal_history':
          return {
            goals: s.entries.filter((e) => e.kind === 'goal'),
            targets: s.history,
          };
        case 'get_current_goals':
          return { goal: s.goal ?? null, targets: s.history[0] ?? null };
        case 'get_body_measurements':
          return { entries: s.entries.filter((e) => e.kind === 'measurement') };
        case 'get_body_composition':
          return { entries: s.composition };
        case 'get_metabolic_measurements':
          return {
            entries: s.composition.filter((e) => e.value.measuredRmr != null),
            predictedBmr: s.goal?.predictedBmr ?? null,
          };
        case 'get_coaching_history':
          return {
            entries: s.entries.filter((e) => ['review', 'proposal', 'checkin'].includes(e.kind)),
          };
      }
    }
    if (personalProgressActions.has(name)) mobile(ctx);
    const input = progressSchemas[name].parse(raw);
    if (!('mutationId' in input)) throw new DomainError('Invalid operation', 'VALIDATION');
    const owner = ctx.subject,
      { id, revision, date } = input;
    if (date > localDate(new Date(), input.timeZone))
      throw new DomainError('Choose today or an earlier date.', 'VALIDATION');
    return mutation(this.db, 'progress', ctx, name, input.mutationId, id, input, async (tx) => {
      if (name === 'update_weigh_in' || name === 'delete_weigh_in') {
        const where = and(
          eq(weighIns.userSubject, owner),
          eq(weighIns.id, id),
          eq(weighIns.revision, revision),
        );
        if (name === 'delete_weigh_in') {
          if (!(await tx.delete(weighIns).where(where).returning({ id: weighIns.id })).length)
            throw conflict();
          return { id, deleted: true };
        }
        const v = progressSchemas.update_weigh_in.parse(input).value;
        if (Date.parse(v.measuredAt) > Date.now() + 60000)
          throw new DomainError('Choose a measurement time in the past.', 'VALIDATION');
        const values = {
          kilograms: String(v.kilograms),
          measuredAt: new Date(v.measuredAt),
          note: v.note ?? null,
          revision: revision + 1,
        };
        const updated =
          revision === 0
            ? await tx
                .insert(weighIns)
                .values({ ...values, id, userSubject: owner })
                .onConflictDoNothing()
                .returning({ id: weighIns.id })
            : await tx.update(weighIns).set(values).where(where).returning({ id: weighIns.id });
        if (!updated.length) throw conflict();
        return { id, revision: revision + 1 };
      }
      const [existing] = await tx.select().from(records).where(owned(owner, id));
      if ((existing?.revision ?? 0) !== revision) throw conflict();
      if (name === 'decide_nutrition_proposal') {
        if (existing?.kind !== 'proposal' || existing.value.status !== 'pending') throw conflict();
        const { approve } = progressSchemas.decide_nutrition_proposal.parse(input);
        if (approve) {
          const { targetRevision, targets } = await this.resolveProposal(tx, owner, existing.value, input.timeZone);
          await writeTargetRevision(tx, owner, targetRevision, targets);
        }
        const value = {
          ...existing.value,
          status: approve ? 'approved' : 'declined',
          decidedAt: new Date().toISOString(),
        };
        await tx
          .update(records)
          .set({ value, revision: revision + 1 })
          .where(owned(owner, id));
        return { id, revision: revision + 1, value };
      }
      if (!(name in kinds) || !('value' in input)) throw new DomainError('Invalid operation', 'VALIDATION');
      const kind = kinds[name as keyof typeof kinds];
      if (existing && (existing.kind !== kind || ['goal', 'review', 'proposal'].includes(kind)))
        throw conflict();
      let value: Record<string, unknown> = {
        ...(input.value as Record<string, unknown>),
      };
      if (kind === 'composition' && value.reportId) {
        const [report] = await tx
          .select()
          .from(records)
          .where(owned(owner, String(value.reportId)));
        if (report?.kind !== 'report')
          throw new DomainError('Report is unavailable for this account', 'VALIDATION');
      }
      if (kind === 'day' || kind === 'checkin') {
        const [same] = await tx
          .select({ id: records.id })
          .from(records)
          .where(and(eq(records.userSubject, owner), eq(records.kind, kind), eq(records.day, date)));
        if (same && same.id !== id) throw conflict();
      }
      if (kind === 'checkin') {
        const s = await snapshot(tx, owner, date, input.timeZone, 7);
        value = {
          ...value,
          summary: {
            ...s.week,
            averageKg: s.weight.average7,
            weeklyChangeKg: s.weight.weeklyChange,
          },
        };
      }
      if (kind === 'proposal') {
        await this.resolveProposal(tx, owner, value, input.timeZone);
        value = { ...value, status: 'pending' };
      }
      if (kind === 'review' || kind === 'proposal')
        value.source = ctx.clientId === 'healthos-mobile' ? 'personal' : 'assistant';
      const row = {
        id,
        userSubject: owner,
        revision: revision + 1,
        day: date,
        kind,
        value,
      };
      if (existing) await tx.update(records).set(row).where(owned(owner, id));
      else await tx.insert(records).values(row);
      return { id, revision: row.revision, kind, date, value };
    });
  }
  private async resolveProposal(tx: Tx, owner: string, value: unknown, zone: string) {
    const { targetRevision } = targetProposalValue.parse(value);
    const patch = proposedTargets.parse(value);
    const [current] = await tx.select().from(nutritionTargets).where(eq(nutritionTargets.userSubject, owner));
    if ((current?.revision ?? 0) !== targetRevision) throw conflict();
    const previous = current?.targets.caloriesKcal;
    if (patch.caloriesKcal !== undefined && patch.caloriesKcal !== previous)
      await this.validateProposal(tx, owner, patch.caloriesKcal, previous, zone);
    const targets = targetsSchema.shape.targets.parse({
      caloriesKcal: null, proteinGrams: null, carbohydrateGrams: null, fatGrams: null, fiberGrams: null,
      ...current?.targets, ...patch,
    });
    return { targetRevision, targets };
  }
  private async validateProposal(tx: Tx, owner: string, kcal: number, previous: number | null | undefined, zone: string) {
    const today = localDate(new Date(), zone);
    const [g] = await tx
      .select()
      .from(records)
      .where(and(eq(records.userSubject, owner), eq(records.kind, 'goal'), lte(records.day, today)))
      .orderBy(desc(records.day), desc(records.recordedAt))
      .limit(1);
    const [rmr] = await tx
      .select()
      .from(records)
      .where(
        and(
          eq(records.userSubject, owner),
          eq(records.kind, 'composition'),
          sql`${records.value} ? 'measuredRmr'`, lte(records.day, today),
        ),
      )
      .orderBy(desc(records.day), desc(records.recordedAt))
      .limit(1);
    const [check] = await tx
      .select()
      .from(records)
      .where(
        and(
          eq(records.userSubject, owner),
          eq(records.kind, 'checkin'),
          sql`${records.day} BETWEEN ${offsetDay(today, -14)} AND ${today}`,
        ),
      )
      .orderBy(desc(records.day), desc(records.recordedAt))
      .limit(1);
    if (
      previous &&
      kcal < previous &&
      check &&
      (Number(check.value.hunger ?? 0) >= 4 ||
        Number(check.value.energy ?? 5) <= 2 ||
        Number(check.value.recovery ?? 5) <= 2 ||
        check.value.performance === 'declining')
    )
      throw new DomainError('Review recent check-in and recovery before lowering the target.', 'VALIDATION');
    if (
      g?.value.eligible === false ||
      (previous != null && (!g?.value.eligible || Math.abs(kcal - previous) > 100)) ||
      kcal < Math.max(1500, Number(rmr?.value.measuredRmr ?? g?.value.predictedBmr ?? 0))
    )
      throw new DomainError(
        'Review goal eligibility, resting energy and the 100 kcal adjustment limit.',
        'VALIDATION',
      );
  }
  async file(ctx: UserContext, id: string) {
    const [r] = await this.db.select().from(records).where(owned(ctx.subject, id));
    if (!r || !['photo', 'report'].includes(r.kind)) throw new DomainError('File not found', 'NOT_FOUND');
    return attachmentSchema.parse(r.value);
  }
  saveFile(ctx: UserContext, a: Attachment, store: () => Promise<void>) {
    return mutation(this.db, 'progress', ctx, 'progress.file', a.id, a.id, a, async (tx) => {
      const inserted = await tx
        .insert(records)
        .values({
          id: a.id,
          userSubject: ctx.subject,
          kind: a.kind,
          day: a.date,
          revision: 1,
          value: a,
        })
        .onConflictDoNothing()
        .returning({ id: records.id });
      if (!inserted.length) throw conflict();
      await store();
      return { id: a.id };
    });
  }
}
