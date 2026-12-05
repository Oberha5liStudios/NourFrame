import { describe, it, expect } from 'vitest';
import {
  dailyWeights,
  adherence,
  energyEstimate,
  offsetDay,
  weightStats,
  localDate,
  type IntakeDay,
} from './progress.js';
const date = '2026-05-31';
const logs: IntakeDay[] = Array.from({ length: 28 }, (_, i) => ({
  date: offsetDay(date, i - 28),
  complete: true,
  target: 2100,
  proteinTarget: 100,
  planned: 1,
  consumed: 2,
  nutrients: { caloriesKcal: 2100, proteinGrams: 100 },
}));
const weights = logs.map((d) => ({ date: d.date, kilograms: 80 }));
const goal = {
  mode: 'lose' as const,
  eligible: true,
  rateKgWeek: -0.25,
  predictedBmr: 1600,
  activityFactor: 1.4,
};
describe('progress', () => {
  it('weights same-day readings equally and uses measured calendar windows', () => {
    expect(localDate('2026-05-01T01:00:00Z', 'America/Denver')).toBe('2026-04-30');
    const pts = [
      { date, kilograms: 80 },
      { date, kilograms: 82 },
      { date: offsetDay(date, -20), kilograms: 76 },
    ];
    expect(dailyWeights(pts).at(-1)?.kilograms).toBe(81);
    expect(weightStats(pts, date).average7).toBe(81);
    expect(weightStats(pts, date).weeklyChange).toBeNull();
  });
  it('distinguishes missing, partial and deliberate zero days', () => {
    const days = [
      { ...logs[0]!, date: offsetDay(date, -2), complete: false },
      {
        ...logs[0]!,
        date: offsetDay(date, -1),
        nutrients: { caloriesKcal: null },
      },
      { ...logs[0]!, date, nutrients: { caloriesKcal: 0 } },
    ];
    const h = adherence(days, date, 7);
    expect(h.completeDays).toBe(2);
    expect(h.assessedDays).toBe(1);
    expect(h.percent).toBe(0);
    expect(h.averages.caloriesKcal).toBeNull();
  });
  it('uses a conservative baseline until coverage supports an estimate', () => {
    expect(energyEstimate(logs.slice(0, 20), weights, date, goal, 1500).kcal).toBe(2100);
    expect(energyEstimate([], [], date).kcal).toBeNull();
    expect(energyEstimate(logs, weights, date, goal, undefined, undefined, 2100)).toMatchObject({
      confidence: 'moderate',
      kcal: 2100,
      suggestion: 2000,
    });
    expect(energyEstimate(logs, weights, date, goal, undefined, { hunger: 5 }, 2100).suggestion).toBeNull();
    expect(
      energyEstimate(logs, weights, date, { ...goal, eligible: false }, undefined, undefined, 2100)
        .suggestion,
    ).toBeNull();
    const withFuture = [
      ...logs,
      {
        ...logs[0]!,
        date: offsetDay(date, 1),
        nutrients: { caloriesKcal: 9000 },
      },
    ];
    expect(energyEstimate(withFuture, weights, date).kcal).toBe(2100);
  });
});
