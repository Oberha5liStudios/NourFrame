import { and, asc, desc, eq, gt, gte, lte, sql } from 'drizzle-orm';
import { randomUUID } from 'node:crypto';
import {
  progressQuery,
  wellnessWrite,
  consentSchema,
  mirrorSchema,
  hevyWorkout,
  type ActivityTool,
} from '@healthos/contracts';
import {
  DomainError,
  workoutSummary,
  strengthHistory,
  offsetDay,
  localDate,
  type UserContext,
} from '@healthos/domain';
import { mutation, type DB } from './mutation.js';
import {
  hevyImports as records,
  hevyLinks as links,
  platformMirrors as mirrors,
  wellnessEntries as wellness,
  idempotencyRecords,
  progressEntries,
  users,
} from './schema.js';
export function requireMobile(ctx: UserContext) {
  if (ctx.clientId !== 'healthos-mobile')
    throw new DomainError('Open this control in the NourFrame app.', 'FORBIDDEN');
}
export class ActivityService {
  constructor(private db: DB) {}
  async wellnessRecord(ctx: UserContext, id: string) {
    requireMobile(ctx);
    const [entry] = await this.db
      .select({
        id: wellness.id,
        kind: wellness.kind,
        day: wellness.day,
        revision: wellness.revision,
        value: wellness.value,
      })
      .from(wellness)
      .where(and(eq(wellness.owner, ctx.subject), eq(wellness.id, id)));
    return { entry: entry ?? null };
  }
  async wellnessFeed(ctx: UserContext, after: number) {
    requireMobile(ctx);
    const rows = await this.db
      .select({
        id: wellness.id,
        kind: wellness.kind,
        day: wellness.day,
        revision: wellness.revision,
        value: wellness.value,
        change: wellness.change,
      })
      .from(wellness)
      .where(and(eq(wellness.owner, ctx.subject), gt(wellness.change, after)))
      .orderBy(asc(wellness.change))
      .limit(50);
    return { rows, cursor: rows.at(-1)?.change ?? after, more: rows.length === 50 };
  }
  async saveWellness(ctx: UserContext, raw: unknown) {
    requireMobile(ctx);
    const q = wellnessWrite.parse(raw);
    return mutation(this.db, 'wellness', ctx, 'wellness.save', q.mutationId, q.id, q, async (tx) => {
      // A phone can withdraw route consent while an earlier write is offline or awaiting its reply.
      if (q.supersedes && q.kind === 'walk') {
        const [receipt] = await tx
          .select({ response: idempotencyRecords.response })
          .from(idempotencyRecords)
          .where(
            and(
              eq(idempotencyRecords.userSubject, ctx.subject),
              eq(idempotencyRecords.operation, 'wellness.save'),
              eq(idempotencyRecords.key, q.supersedes),
            ),
          );
        const sent = (receipt?.response as { result?: { id: string; revision: number } } | undefined)?.result;
        if (sent?.id === q.id && sent.revision === q.revision + 1) return sent;
      }
      const where = and(eq(wellness.owner, ctx.subject), eq(wellness.id, q.id));
      const [prev] = await tx
        .select({ kind: wellness.kind, revision: wellness.revision })
        .from(wellness)
        .where(where);
      if ((prev?.revision ?? 0) !== q.revision || (prev && prev.kind !== q.kind))
        throw new DomainError('This record was updated on another device.', 'CONFLICT');
      const revision = q.revision + 1,
        values = { kind: q.kind, day: q.day, revision, value: q.value };
      if (prev)
        await tx
          .update(wellness)
          .set({ ...values, change: sql`nextval('wellness_change_seq')` })
          .where(where);
      else await tx.insert(wellness).values({ ...values, id: q.id, owner: ctx.subject });
      return { id: q.id, revision };
    });
  }
  async enable(ctx: UserContext, raw: unknown) {
    requireMobile(ctx);
    const q = consentSchema.parse(raw),
      r = { ...q, owner: ctx.subject, consent: randomUUID(), days: [], updatedAt: new Date() };
    await this.db.transaction(async (tx) => {
      await tx.insert(users).values({ subject: ctx.subject }).onConflictDoNothing();
      await tx.insert(mirrors).values(r).onConflictDoUpdate({ target: mirrors.owner, set: r });
    });
    return { consent: r.consent };
  }
  async mirror(ctx: UserContext, raw: unknown) {
    requireMobile(ctx);
    const q = mirrorSchema.parse(raw);
    return this.db.transaction(async (tx) => {
      const where = and(eq(mirrors.owner, ctx.subject), eq(mirrors.consent, q.consent));
      const [r] = await tx.select().from(mirrors).where(where).for('update');
      if (!r) throw new DomainError('Device sync has been disabled or replaced.', 'CONFLICT');
      if (
        q.days.some((d) => !r.categories.includes(d.metric)) ||
        new Set(q.days.map((d) => d.day + d.metric)).size !== q.days.length
      )
        throw new DomainError('Invalid summary categories or repeated day.', 'VALIDATION');
      await tx.update(mirrors).set({ days: q.days, updatedAt: new Date() }).where(where);
      return { count: q.days.length };
    });
  }
  async removeMirror(ctx: UserContext, consent: string) {
    requireMobile(ctx);
    await this.db.delete(mirrors).where(and(eq(mirrors.owner, ctx.subject), eq(mirrors.consent, consent)));
    return { removed: true };
  }
  async backup(ctx: UserContext) {
    requireMobile(ctx);
    const [r] = await this.db
      .select({
        consent: mirrors.consent,
        device: mirrors.device,
        platform: mirrors.platform,
        days: mirrors.days,
        categories: mirrors.categories,
        updatedAt: mirrors.updatedAt,
      })
      .from(mirrors)
      .where(eq(mirrors.owner, ctx.subject));
    return { mirror: r ?? null };
  }
  async catalog(ctx: UserContext) {
    requireMobile(ctx);
    const rows = await this.db
      .select({ kind: records.kind, document: records.document })
      .from(records)
      .where(eq(records.owner, ctx.subject))
      .orderBy(desc(records.observedAt));
    return { records: rows };
  }
  async read(ctx: UserContext, name: ActivityTool, raw: unknown) {
    const q = progressQuery.parse(raw),
      start = offsetDay(q.date, 1 - q.days),
      owner = ctx.subject;
    const checks = await this.db
      .select({ date: progressEntries.day, value: progressEntries.value })
      .from(progressEntries)
      .where(
        and(
          eq(progressEntries.userSubject, owner),
          eq(progressEntries.kind, 'checkin'),
          gte(progressEntries.day, start),
          lte(progressEntries.day, q.date),
        ),
      )
      .orderBy(desc(progressEntries.day));
    const wanted =
      name === 'get_workout_history' ||
      name === 'get_workout_summary' ||
      name === 'get_strength_progression' ||
      name === 'get_walk_history' ||
      name === 'get_activity_history';
    const workouts = wanted
      ? (
          await this.db
            .select({ doc: records.document })
            .from(records)
            .innerJoin(links, eq(links.owner, records.owner))
            .where(
              and(
                eq(records.owner, owner),
                eq(records.kind, 'workout'),
                ctx.clientId === 'healthos-mobile' ? undefined : eq(links.share, true),
                sql`${records.observedAt} >= (${start}::date::timestamp AT TIME ZONE ${q.timeZone}) AND ${records.observedAt} < ((${q.date}::date+1)::timestamp AT TIME ZONE ${q.timeZone})`,
              ),
            )
            .orderBy(desc(records.observedAt))
        ).map((r) => hevyWorkout.parse(r.doc))
      : [];
    const summary = workouts.map(workoutSummary);
    if (name === 'get_workout_history') return { workouts, source: 'Hevy' };
    if (name === 'get_workout_summary')
      return {
        workouts: summary,
        count: summary.length,
        minutes: summary.reduce((a, w) => a + w.minutes, 0),
        volumeKg: summary.some((w) => w.volumeKg !== null)
          ? summary.reduce((a, w) => a + (w.volumeKg ?? 0), 0)
          : null,
      };
    if (name === 'get_strength_progression') return { exercises: strengthHistory(workouts), source: 'Hevy' };
    // Platform summaries are private to the mobile client, including when an assistant has health:read.
    const mirror = ctx.clientId === 'healthos-mobile' ? (await this.backup(ctx)).mirror : null;
    const days = (mirror?.days ?? []).filter((d) => d.day >= start && d.day <= q.date);
    const manual = checks.map((c) => ({
      weekEnding: c.date,
      averageDailySteps: c.value.steps ?? null,
      sleepRating: c.value.sleep ?? null,
      recoveryRating: c.value.recovery ?? null,
      energyRating: c.value.energy ?? null,
      source: 'Weekly check-in',
    }));
    if (name === 'get_step_history')
      return {
        days: days.filter((d) => d.metric === 'steps'),
        weekly: manual.map((v) => ({ weekEnding: v.weekEnding, averageDailySteps: v.averageDailySteps })),
      };
    if (name === 'get_sleep_summary' || name === 'get_recovery_summary')
      return {
        days: days.filter((d) =>
          name === 'get_sleep_summary'
            ? d.metric === 'sleep'
            : ['sleep', 'restingHeartRate', 'heartRate'].includes(d.metric),
        ),
        weekly: manual,
      };
    const isWalk = (title: string) => /^(walk|walking)( \(.*\))?$/i.test(title.trim());
    const walks = workouts
      .filter((w) => w.exercises.length > 0 && w.exercises.every((ex) => isWalk(ex.title)))
      .map(workoutSummary);
    const deviceWalks = await this.db
      .select({
        id: wellness.id,
        day: wellness.day,
        start: sql<string>`${wellness.value}->>'start'`,
        end: sql<string>`${wellness.value}->>'end'`,
        meters: sql<number>`(${wellness.value}->>'meters')::float8`,
        activeMs: sql<number>`(${wellness.value}->>'activeMs')::float8`,
      })
      .from(wellness)
      .where(
        and(
          eq(wellness.owner, owner),
          eq(wellness.kind, 'walk'),
          gte(wellness.day, start),
          lte(wellness.day, q.date),
          sql`${wellness.value} IS NOT NULL`,
          ctx.clientId === 'healthos-mobile' ? undefined : sql`${wellness.value}->>'shareSummary'='true'`,
        ),
      )
      .orderBy(desc(wellness.day));
    const gps = deviceWalks
      .filter(
        (g) =>
          !walks.some((w) => {
            const a = Date.parse(g.start),
              b = Date.parse(g.end),
              c = Date.parse(w.start),
              d = Date.parse(w.end);
            const overlap = Math.min(b, d) - Math.max(a, c);
            return overlap > 0 && overlap >= 0.7 * Math.min(b - a, d - c);
          }),
      )
      .map((g) => ({ ...g, title: 'GPS walk', source: 'NourFrame GPS', minutes: g.activeMs / 60000 }));
    if (name === 'get_activity_history')
      return {
        days,
        workouts: [...summary, ...gps]
          .map((w) => ({ ...w, day: localDate(w.start, q.timeZone) }))
          .sort((a, b) => Date.parse(b.start) - Date.parse(a.start)),
        weekly: manual,
      };
    return {
      days: days.filter((d) => d.metric === 'distance'),
      walks: [...walks, ...gps].sort((a, b) => Date.parse(b.start) - Date.parse(a.start)),
      coverage: 'Recorded GPS walks and Hevy walking sessions. Platform distance covers the whole day.',
    };
  }
}
