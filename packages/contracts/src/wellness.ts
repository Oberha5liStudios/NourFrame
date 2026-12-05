import { z } from 'zod';

const whole = z.number().int().nonnegative();
const finite = z.number().finite().nonnegative();
const minute = whole.max(1439);
const kinds = ['water', 'goals', 'schedule', 'dose', 'walk'] as const;
export const wellnessKind = z.enum(kinds);
export const wellnessValue = z.discriminatedUnion('kind', [
  z.strictObject({ kind: z.literal('water'), ml: whole.min(1).max(10000), at: z.iso.datetime() }),
  z.strictObject({
    kind: z.literal('goals'),
    waterMl: whole.min(1).max(20000).nullable(),
    steps: whole.min(1).max(150000),
    walkMinutes: whole.min(1).max(1440),
  }),
  z.strictObject({
    kind: z.literal('schedule'),
    name: z.string().trim().min(1).max(100),
    dose: z.number().positive().max(1e7),
    unit: z.string().trim().min(1).max(32),
    times: z
      .array(minute)
      .min(1)
      .max(8)
      .refine((t) => new Set(t).size === t.length),
    reminders: z.boolean(),
    through: z.iso.date().nullable(),
  }),
  z.strictObject({
    kind: z.literal('dose'),
    scheduleId: z.uuid(),
    minute,
    status: z.enum(['taken', 'skipped']),
    name: z.string().min(1).max(100),
    dose: z.number().positive().max(1e7),
    unit: z.string().min(1).max(32),
  }),
  z
    .strictObject({
      kind: z.literal('walk'),
      start: z.iso.datetime(),
      end: z.iso.datetime(),
      activeMs: whole,
      meters: finite,
      ascent: finite.nullable(),
      kcal: finite.nullable(),
      shareSummary: z.boolean(),
      route: z
        .array(z.tuple([z.number().min(-90).max(90), z.number().min(-180).max(180), whole]))
        .max(3000)
        .optional(),
    })
    .refine(
      (w) =>
        Date.parse(w.end) >= Date.parse(w.start) &&
        w.activeMs <= Date.parse(w.end) - Date.parse(w.start) + 1000,
    ),
]);
export const wellnessWrite = z
  .strictObject({
    id: z.uuid(),
    mutationId: z.uuid(),
    supersedes: z.uuid().optional(),
    revision: whole,
    day: z.iso.date(),
    kind: wellnessKind,
    value: wellnessValue.nullable(),
  })
  .refine((r) => !r.value || r.value.kind === r.kind);
export type WellnessValue = z.infer<typeof wellnessValue>;
