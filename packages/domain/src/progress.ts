import type { Goal, CheckIn, Nutrients } from '@healthos/contracts';
export const offsetDay = (date: string, n: number) =>
  new Date(Date.parse(date) + n * 86400000).toISOString().slice(0, 10);
export const dayNumber = (date: string) => Date.parse(date) / 86400000;
export const mean = (v: number[]) => (v.length ? v.reduce((a, b) => a + b, 0) / v.length : null);
export const localDate = (instant: Date | string, zone: string) =>
  new Intl.DateTimeFormat('en-CA', {
    timeZone: zone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date(instant));
export interface WeightPoint {
  date: string;
  kilograms: number;
}
export interface IntakeDay {
  date: string;
  complete: boolean;
  nutrients: Partial<Nutrients>;
  target: number | null;
  proteinTarget: number | null;
  restaurant?: number;
  home?: number;
  planned: number;
  consumed: number;
}
export function dailyWeights(entries: WeightPoint[]) {
  const groups = new Map<string, number[]>();
  for (const e of entries) {
    const values = groups.get(e.date) ?? [];
    values.push(e.kilograms);
    groups.set(e.date, values);
  }
  return [...groups]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([date, values]) => ({ date, kilograms: mean(values)! }));
}
function windowOf<T extends { date: string }>(entries: T[], end: string, days: number) {
  const start = offsetDay(end, 1 - days);
  return entries.filter((e) => e.date >= start && e.date <= end);
}
function rate(points: WeightPoint[]) {
  if (points.length < 2) return null;
  const xs = points.map((p) => dayNumber(p.date)),
    x = mean(xs)!,
    y = mean(points.map((p) => p.kilograms))!;
  const variance = xs.reduce((s, v) => s + (v - x) ** 2, 0);
  return variance
    ? (points.reduce((s, p, i) => s + (xs[i]! - x) * (p.kilograms - y), 0) / variance) * 7
    : null;
}
export function weightStats(all: WeightPoint[], date: string, goal?: Goal) {
  const points = dailyWeights(all.filter((p) => p.date <= date)),
    first = points[0],
    last = points.at(-1);
  const average = (n: number) => mean(windowOf(points, date, n).map((x) => x.kilograms));
  const recent = average(7),
    prior = mean(windowOf(points, offsetDay(date, -7), 7).map((p) => p.kilograms));
  const change = recent !== null && prior !== null ? recent - prior : null;
  return {
    average7: recent,
    average14: average(14),
    weeklyChange: change,
    weeklyPercent: change !== null && prior ? (change / prior) * 100 : null,
    trend30KgPerWeek: rate(windowOf(points, date, 30)),
    totalChange: last && first ? last.kilograms - first.kilograms : null,
    remainingKg: goal?.targetKg && last ? goal.targetKg - last.kilograms : null,
    points,
  };
}
export function adherence(days: IntakeDay[], date: string, length: number) {
  const entries = windowOf(days, date, length),
    complete = entries.filter((d) => d.complete);
  const known = complete.filter((d) => d.nutrients.caloriesKcal != null && d.target != null && d.target > 0);
  const met = (d: IntakeDay) => Math.abs(d.nutrients.caloriesKcal! / d.target! - 1) <= 0.10000001;
  const assessed = new Map(
    days
      .filter(
        (d) =>
          d.date <= date &&
          d.complete &&
          d.nutrients.caloriesKcal != null &&
          d.target != null &&
          d.target > 0,
      )
      .map((d) => [d.date, met(d)]),
  );
  let streak = 0;
  for (let day = assessed.has(date) ? date : offsetDay(date, -1); assessed.get(day); day = offsetDay(day, -1))
    streak++;
  const proteins = complete.filter((d) => d.nutrients.proteinGrams != null && d.proteinTarget);
  const averages = Object.fromEntries(
    [...new Set(complete.flatMap((d) => Object.keys(d.nutrients)))].map((key) => {
      const values = complete.map((d) => d.nutrients[key as keyof Nutrients]);
      return [key, values.every((v) => typeof v === 'number') ? mean(values as number[]) : null];
    }),
  );
  return {
    completeDays: complete.length,
    assessedDays: known.length,
    metDays: known.filter(met).length,
    percent: known.length ? (100 * known.filter(met).length) / known.length : null,
    proteinPercent: proteins.length
      ? (100 * proteins.filter((d) => d.nutrients.proteinGrams! >= d.proteinTarget!).length) / proteins.length
      : null,
    streak,
    averages,
    restaurantEntries: entries.reduce((sum, e) => sum + (e.restaurant ?? 0), 0),
    homePreparedEntries: entries.reduce((sum, e) => sum + (e.home ?? 0), 0),
    unspecifiedEntries: entries.reduce((sum, e) => sum + e.consumed - (e.home ?? 0) - (e.restaurant ?? 0), 0),
    plannedMeals: entries.reduce((s, d) => s + d.planned, 0),
    loggedMeals: entries.reduce((s, d) => s + d.consumed, 0),
  };
}
export function energyEstimate(
  days: IntakeDay[],
  all: WeightPoint[],
  date: string,
  goal?: Goal,
  rmr?: number,
  check?: CheckIn,
  currentTarget?: number,
  previousCheck?: CheckIn,
) {
  const end = offsetDay(date, -1),
    logs = windowOf(days, end, 28).filter((d) => d.complete && d.nutrients.caloriesKcal != null);
  const points = windowOf(dailyWeights(all), end, 28);
  const left = windowOf(points, offsetDay(end, -21), 7),
    right = windowOf(points, end, 7);
  const intake = mean(logs.map((d) => d.nutrients.caloriesKcal!));
  const baseline = rmr ?? goal?.predictedBmr;
  let kcal = baseline && goal?.activityFactor ? Math.round(baseline * goal.activityFactor) : null;
  let basis = kcal
    ? rmr
      ? 'Measured RMR × selected activity factor'
      : 'Predicted BMR × selected activity factor'
    : 'Insufficient information';
  let confidence = 'insufficient',
    suggestion: number | null = null;
  if (kcal) confidence = 'initial';
  if (logs.length >= 24 && left.length >= 3 && right.length >= 3 && intake != null) {
    const delta = mean(right.map((p) => p.kilograms))! - mean(left.map((p) => p.kilograms))!;
    const span = mean(right.map((p) => dayNumber(p.date)))! - mean(left.map((p) => dayNumber(p.date)))!;
    const estimate = Math.round(intake - (delta / span) * 7700);
    if (estimate >= 1000 && estimate <= 6500) {
      kcal = estimate;
      basis = '28-day recorded intake and change between averaged weight measurements';
      confidence = 'moderate';
      if (
        goal?.eligible &&
        currentTarget &&
        Math.abs(goal.rateKgWeek) <= Math.min(0.45, mean(right.map((p) => p.kilograms))! * 0.005)
      ) {
        const desired = Math.round((estimate + goal.rateKgWeek * 1100) / 25) * 25;
        const difference = Math.max(-100, Math.min(100, desired - currentTarget));
        const lowerActivity =
          check?.steps != null && previousCheck?.steps != null && check.steps < previousCheck.steps * 0.8;
        const poorRecovery =
          lowerActivity ||
          check?.performance === 'declining' ||
          (check?.hunger ?? 0) >= 4 ||
          (check?.recovery ?? 5) <= 2 ||
          (check?.energy ?? 5) <= 2 ||
          (check?.workoutsPlanned != null &&
            check.workoutsCompleted != null &&
            check.workoutsCompleted < check.workoutsPlanned);
        if (
          Math.abs(difference) >= 25 &&
          !(difference < 0 && poorRecovery) &&
          currentTarget + difference >= Math.max(1500, baseline ?? 0) &&
          currentTarget + difference <= 6500
        )
          suggestion = currentTarget + difference;
      }
    }
  }
  return {
    kcal,
    basis,
    confidence,
    completeDays: logs.length,
    windowDays: 28,
    earlyWeightDays: left.length,
    recentWeightDays: right.length,
    suggestion,
  };
}
