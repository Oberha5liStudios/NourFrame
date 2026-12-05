import type { HevyWorkout } from '@healthos/contracts';

export function workoutSummary(w: HevyWorkout) {
  let volume = 0,
    weighted = 0,
    sets = 0;
  for (const e of w.exercises)
    for (const s of e.sets) {
      sets++;
      if (s.weight_kg != null && s.weight_kg > 0 && s.reps != null) {
        weighted++;
        volume += s.weight_kg * s.reps;
      }
    }
  return {
    id: w.id,
    title: w.title,
    start: w.start_time,
    end: w.end_time,
    minutes: Math.max(0, (Date.parse(w.end_time) - Date.parse(w.start_time)) / 60000),
    sets,
    volumeKg: weighted ? volume : null,
    source: 'Hevy',
  };
}
export function strengthHistory(workouts: HevyWorkout[]) {
  const byExercise = new Map<
    string,
    {
      id: string;
      title: string;
      history: { date: string; kg: number; reps: number }[];
      bestKg: number | null;
      bestReps: number | null;
    }
  >();
  for (const w of [...workouts].sort((a, b) => Date.parse(a.start_time) - Date.parse(b.start_time)))
    for (const e of w.exercises) {
      const row = byExercise.get(e.exercise_template_id) ?? {
        id: e.exercise_template_id,
        title: e.title,
        history: [],
        bestKg: null,
        bestReps: null,
      };
      const working = e.sets.filter((s) => s.type !== 'warmup');
      for (const set of working) if (set.reps != null) row.bestReps = Math.max(row.bestReps ?? 0, set.reps);
      const best = working
        .filter((s) => s.weight_kg != null && s.weight_kg > 0 && s.reps != null && s.reps > 0)
        .sort((a, b) => b.weight_kg! - a.weight_kg! || b.reps! - a.reps!)[0];
      if (best) {
        row.history.push({ date: w.start_time, kg: best.weight_kg!, reps: best.reps! });
        row.bestKg = Math.max(row.bestKg ?? 0, best.weight_kg!);
      }
      byExercise.set(row.id, row);
    }
  return [...byExercise.values()];
}
