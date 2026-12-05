import type { WeighInRecord } from './types.js';
import { dailyWeights, localDate, offsetDay, mean } from './progress.js';
export function rollingAverage(entries: readonly WeighInRecord[], days: number, zone = 'UTC') {
  const points = dailyWeights(
    entries.map((e) => ({
      date: localDate(e.measuredAt, zone),
      kilograms: e.kilograms,
    })),
  );
  return points.map((p) => ({
    date: p.date,
    kilograms:
      Math.round(
        mean(
          points
            .filter((q) => q.date >= offsetDay(p.date, 1 - days) && q.date <= p.date)
            .map((q) => q.kilograms),
        )! * 1000,
      ) / 1000,
  }));
}
