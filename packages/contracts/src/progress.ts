import { z } from 'zod';

const day = z.iso.date(),
  uuid = z.uuid(),
  instant = z.iso.datetime({ offset: true });
const text = z.string().trim().max(1500),
  positive = z.number().positive();
const write = z.object({
  id: uuid,
  mutationId: uuid,
  revision: z.number().int().nonnegative().default(0),
  date: day,
  timeZone: z
    .string()
    .max(80)
    .refine((v) => {
      try {
        new Intl.DateTimeFormat('en', { timeZone: v });
        return true;
      } catch {
        return false;
      }
    })
    .default('UTC'),
});
export const progressQuery = z.object({
  date: day,
  timeZone: z
    .string()
    .max(80)
    .refine((v) => {
      try {
        new Intl.DateTimeFormat('en', { timeZone: v });
        return true;
      } catch {
        return false;
      }
    }),
  days: z.number().int().min(7).max(366).default(56),
});
const composition = z
  .object({
    method: z.string().trim().min(1).max(100),
    source: text.optional(),
    note: text.optional(),
    weightKg: positive.max(700).optional(),
    bodyFatPct: positive.lt(100).optional(),
    fatMassKg: positive.max(700).optional(),
    fatFreeMassKg: positive.max(700).optional(),
    leanSoftTissueKg: positive.max(700).optional(),
    boneMineralKg: positive.max(30).optional(),
    muscleKg: positive.max(400).optional(),
    measuredRmr: positive.max(8000).optional(),
    reportId: uuid.optional(),
  })
  .refine(
    (c) =>
      [
        c.bodyFatPct,
        c.weightKg,
        c.fatMassKg,
        c.fatFreeMassKg,
        c.leanSoftTissueKg,
        c.boneMineralKg,
        c.muscleKg,
        c.measuredRmr,
      ].some((v) => v != null),
    'Enter a measured value',
  )
  .refine(
    (c) =>
      !c.weightKg ||
      [c.fatMassKg, c.fatFreeMassKg, c.leanSoftTissueKg, c.muscleKg].every(
        (m) => m == null || m <= c.weightKg!,
      ),
    'Component mass exceeds body weight',
  );
const rating = z.number().int().min(1).max(5).optional(),
  workouts = z.number().int().min(0).max(100);
const checkin = z
  .object({
    hunger: rating,
    energy: rating,
    sleep: rating,
    recovery: rating,
    steps: z.number().int().min(0).max(200000).optional(),
    workoutsPlanned: workouts.optional(),
    workoutsCompleted: workouts.optional(),
    strength: text.optional(),
    performance: z.enum(['improving', 'steady', 'declining']).optional(),
    notes: text.optional(),
  })
  .refine((c) => Object.values(c).some((v) => v !== undefined && v !== ''), 'Record at least one observation')
  .refine(
    (c) =>
      (c.workoutsCompleted == null && c.workoutsPlanned == null) ||
      (c.workoutsCompleted != null && c.workoutsPlanned != null),
    'Enter both planned and completed workout counts',
  );
const goal = z
  .object({
    mode: z.enum(['maintain', 'lose', 'gain', 'composition']),
    targetKg: positive.min(20).max(700).optional(),
    targetBodyFatPct: positive.lt(100).optional(),
    rateKgWeek: z.number().min(-0.45).max(0.45),
    eligible: z.boolean(),
    activityFactor: z.number().min(1.2).max(2.5).optional(),
    predictedBmr: positive.min(500).max(6000).optional(),
    trainingCalories: z.number().int().min(1500).max(6500).optional(),
    restCalories: z.number().int().min(1500).max(6500).optional(),
  })
  .refine(
    (g) =>
      g.mode === 'lose' ? g.rateKgWeek <= 0 : g.mode === 'gain' ? g.rateKgWeek >= 0 : g.rateKgWeek === 0,
    'Rate must match the selected goal',
  );
const review = z.object({
  observations: text.min(1),
  nutrition: text.optional(),
  activity: text.optional(),
  mealPlan: text.optional(),
  milestones: text.optional(),
  questions: text.optional(),
});
export const proposedTargets = z.object({
  caloriesKcal: z.number().int().min(1500).max(6500).optional(),
  proteinGrams: z.number().nonnegative().optional(),
  carbohydrateGrams: z.number().nonnegative().optional(),
  fatGrams: z.number().nonnegative().optional(),
  fiberGrams: z.number().nonnegative().optional(),
});
export const targetProposalValue = proposedTargets.extend({
  reason: text.min(1),
  targetRevision: z.number().int().nonnegative(),
}).refine(value => Object.keys(proposedTargets.parse(value)).length > 0, 'Include at least one nutrition target');
export const progressSchemas = {
  get_progress_summary: progressQuery,
  get_weight_trends: progressQuery,
  get_adherence_summary: progressQuery,
  get_estimated_energy_expenditure: progressQuery,
  get_weekly_check_in: progressQuery,
  get_coaching_history: progressQuery,
  get_body_composition: progressQuery,
  get_body_measurements: progressQuery,
  get_metabolic_measurements: progressQuery,
  get_current_goals: progressQuery,
  get_goal_history: progressQuery,
  log_body_composition: write.extend({ value: composition }),
  log_body_measurement: write.extend({
    value: z.object({
      name: z.string().trim().min(1).max(80),
      centimeters: positive.max(500),
      note: text.optional(),
    }),
  }),
  create_weekly_check_in: write.extend({ value: checkin }),
  save_coaching_review: write.extend({ value: review }),
  propose_nutrition_target_update: write.extend({
    value: targetProposalValue,
  }),
  save_progress_goal: write.extend({ value: goal }),
  set_diary_completeness: write.extend({
    value: z.object({
      complete: z.boolean(),
      dayType: z.enum(['regular', 'training', 'rest']).default('regular'),
    }),
  }),
  update_weigh_in: write.extend({
    value: z.object({
      measuredAt: instant,
      kilograms: z.number().min(20).max(700),
      note: text.optional(),
    }),
  }),
  delete_weigh_in: write,
  decide_nutrition_proposal: write.extend({ approve: z.boolean() }),
} as const;
export type ProgressAction = keyof typeof progressSchemas;
export const personalProgressActions = new Set<ProgressAction>([
  'decide_nutrition_proposal',
  'save_progress_goal',
  'set_diary_completeness',
]);
export type Composition = z.infer<typeof composition>;
export type Goal = z.infer<typeof goal>;
export type CheckIn = z.infer<typeof checkin>;
export const attachmentSchema = z
  .object({
    id: uuid,
    date: day,
    kind: z.enum(['photo', 'report']),
    mime: z.enum(['image/jpeg', 'image/png', 'application/pdf']),
    sha256: z.string().regex(/^[a-f0-9]{64}$/),
    bytes: z
      .number()
      .int()
      .positive()
      .max(12 * 1024 * 1024),
  })
  .refine(
    (a) => (a.kind === 'report' ? a.mime === 'application/pdf' : a.mime.startsWith('image/')),
    'Unsupported file type',
  );
export type Attachment = z.infer<typeof attachmentSchema>;
