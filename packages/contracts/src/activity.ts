import { z } from 'zod';
import { progressQuery } from './progress.js';

export const healthMetrics = [
  'steps',
  'distance',
  'activeEnergy',
  'workouts',
  'weight',
  'bodyFat',
  'sleep',
  'restingHeartRate',
  'heartRate',
] as const;
export const metricSchema = z.enum(healthMetrics);
export const platformSchema = z.enum(['healthConnect', 'healthKit']);
export const consentSchema = z.object({
  platform: platformSchema,
  device: z.uuid(),
  categories: z.array(metricSchema).min(1).max(9),
});
export const activityDay = z.object({
  day: z.iso.date(),
  metric: metricSchema,
  value: z.number().finite().nonnegative(),
  source: z.string().min(1).max(220),
});
export const mirrorSchema = z.object({ consent: z.uuid(), days: z.array(activityDay).max(300) });
export const hevyKeySchema = z.object({ key: z.string().trim().min(12).max(512) });
export const activityTools = {
  get_workout_history: progressQuery,
  get_workout_summary: progressQuery,
  get_strength_progression: progressQuery,
  get_activity_history: progressQuery,
  get_step_history: progressQuery,
  get_walk_history: progressQuery,
  get_sleep_summary: progressQuery,
  get_recovery_summary: progressQuery,
};
export type ActivityTool = keyof typeof activityTools;
export type ActivityDay = z.infer<typeof activityDay>;
const nullable = z.number().finite().nullish();
export const trainingSet = z.object({
  type: z.string().nullish(),
  index: nullable,
  weight_kg: nullable,
  reps: nullable,
  duration_seconds: nullable,
  distance_meters: nullable,
  rpe: nullable,
  custom_metric: nullable,
});
export const trainingExercise = z.object({
  title: z.string(),
  exercise_template_id: z.string(),
  sets: z.array(trainingSet),
});
export const hevyWorkout = z.object({
  id: z.string().min(1),
  title: z.string(),
  start_time: z.iso.datetime({ offset: true }),
  end_time: z.iso.datetime({ offset: true }),
  updated_at: z.iso.datetime({ offset: true }),
  routine_id: z.string().nullish(),
  exercises: z.array(trainingExercise),
});
export type HevyWorkout = z.infer<typeof hevyWorkout>;
export const hevyRoutine = z.object({
  id: z.string(),
  title: z.string(),
  exercises: z.array(trainingExercise),
});
export const hevyTemplate = z.object({
  id: z.string(),
  title: z.string(),
  type: z.string(),
  primary_muscle_group: z.string().nullish(),
  equipment: z.string().nullish(),
});
const measureKeys = [
  'weight_kg',
  'lean_mass_kg',
  'fat_percent',
  'neck_cm',
  'shoulder_cm',
  'chest_cm',
  'left_bicep_cm',
  'right_bicep_cm',
  'left_forearm_cm',
  'right_forearm_cm',
  'abdomen',
  'waist',
  'hips',
  'left_thigh',
  'right_thigh',
  'left_calf',
  'right_calf',
];
export const hevyMeasurement = z.object({
  date: z.iso.date(),
  ...Object.fromEntries(measureKeys.map((k) => [k, nullable])),
});
export const hevyEvent = z.discriminatedUnion('type', [
  z.object({ type: z.literal('updated'), workout: hevyWorkout }),
  z.object({ type: z.literal('deleted'), id: z.string(), deleted_at: z.iso.datetime({ offset: true }) }),
]);
