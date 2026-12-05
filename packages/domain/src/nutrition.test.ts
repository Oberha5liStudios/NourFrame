import { describe, expect, it } from 'vitest';
import { scaleNutrients, sumNutrientsStrict } from './nutrition.js';

describe('nutrition calculations', () => {
  it('preserves unknown nutrients while scaling', () => {
    expect(scaleNutrients({ caloriesKcal: 400, proteinGrams: 30, carbohydrateGrams: null, fatGrams: 10, fiberGrams: null }, 0.5))
      .toEqual({ caloriesKcal: 200, proteinGrams: 15, carbohydrateGrams: null, fatGrams: 5, fiberGrams: null });
  });

  it('does not misrepresent a missing value as zero in a total', () => {
    const total = sumNutrientsStrict([
      { caloriesKcal: 400, proteinGrams: 30, carbohydrateGrams: null, fatGrams: 10, fiberGrams: 4 },
      { caloriesKcal: 200, proteinGrams: 20, carbohydrateGrams: 10, fatGrams: 5, fiberGrams: 3 },
    ]);
    expect(total).toEqual({ caloriesKcal: 600, proteinGrams: 50, carbohydrateGrams: null, fatGrams: 15, fiberGrams: 7 });
  });
});

