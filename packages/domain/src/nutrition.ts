import type { DiaryInput, Food, FoodSnapshot, Nutrients } from '@healthos/contracts';
import { DomainError } from './types.js';

const keys: ReadonlyArray<keyof Nutrients> = [
  'caloriesKcal',
  'proteinGrams',
  'carbohydrateGrams',
  'fatGrams',
  'fiberGrams',
];

export function scaleNutrients(value: Nutrients, factor: number): Nutrients {
  return Object.fromEntries(
    Object.entries(value).map(([key, n]) => [key, n == null ? null : round(n * factor)]),
  ) as unknown as Nutrients;
}

/** A total remains unknown if any contributing value is unknown. */
export function sumNutrientsStrict(values: readonly Nutrients[]): Nutrients {
  return Object.fromEntries(
    [...new Set([...keys, ...values.flatMap(v => Object.keys(v) as (keyof Nutrients)[])])].map((key) => {
      const entries = values.map((value) => value[key]);
      return [key, entries.some((entry) => entry == null)
        ? null
        : round((entries as number[]).reduce((sum, entry) => sum + entry, 0))];
    }),
  ) as unknown as Nutrients;
}

const mass = { g: 1, oz: 28.349523125, lb: 453.59237 };
const volume = { ml: 1, 'fl oz': 29.5735295625, cup: 236.5882365, tbsp: 14.78676478125, tsp: 4.92892159375 };
export function servingFactor(food: FoodSnapshot, {amount, unit}: DiaryInput['quantity']) {
  if (unit === 'serving') return amount;
  if (unit in mass && food.gramsPerServing) return amount * mass[unit as keyof typeof mass] / food.gramsPerServing;
  if (unit in volume && food.mlPerServing) return amount * volume[unit as keyof typeof volume] / food.mlPerServing;
  throw new DomainError('This unit needs a measured weight or volume per serving.', 'VALIDATION');
}

export function prepareFood(food: Food): Food {
  if (food.kind === 'food') return food;
  const ingredients = food.ingredients.map(i => scaleNutrients(i.food.nutrients, servingFactor(i.food, i.quantity)));
  return { ...food, estimated: food.estimated || food.ingredients.some(i => i.food.estimated),
    nutrients: scaleNutrients(sumNutrientsStrict(ingredients), 1 / food.yieldServings) };
}

function round(value: number): number {
  return Math.round((value + Number.EPSILON) * 1000) / 1000;
}

