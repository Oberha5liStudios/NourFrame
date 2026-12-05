import { randomUUID } from 'node:crypto';
import type { GroceryIngredient, GroceryItem, MealDetails, PantryItem } from '@healthos/contracts';

const measures: Record<string, [string, number]> = {
  g: ['g', 1],
  kg: ['g', 1000],
  oz: ['g', 28.349523125],
  lb: ['g', 453.59237],
  ml: ['ml', 1],
  l: ['ml', 1000],
  'fl oz': ['ml', 29.5735295625],
  cup: ['ml', 236.5882365],
  tbsp: ['ml', 14.78676478125],
  tsp: ['ml', 4.92892159375],
};
function measure(i: GroceryIngredient) {
  const [unit, factor] = measures[i.unit] ?? [i.unit, 1];
  return {
    key: JSON.stringify([i.name.trim().toLowerCase(), i.state, unit]),
    unit: unit as GroceryItem['unit'],
    amount: i.amount * factor,
  };
}
export function groceries(
  meals: (MealDetails | null)[],
  pantry: PantryItem[],
  confirmed: string[],
  day: string,
  round: boolean,
): GroceryItem[] {
  const needed = new Map<string, GroceryItem>();
  for (const meal of meals) {
    if (!meal || meal.restaurant) continue;
    for (const ingredient of meal.ingredients) {
      if (ingredient.excluded) continue;
      const { key, unit, amount } = measure(ingredient);
      const row = needed.get(key) ?? {
        ...ingredient,
        id: randomUUID(),
        purchased: false,
        staple: false,
        unit,
        amount: 0,
      };
      row.amount += amount * meal.household;
      needed.set(key, row);
    }
  }
  for (const item of pantry) {
    if ((item.uncertain && !confirmed.includes(item.id)) || (item.expiresOn && item.expiresOn < day))
      continue;
    const { key, amount } = measure(item);
    const row = needed.get(key);
    if (row) row.amount -= amount;
  }
  return [...needed.values()]
    .filter((i) => i.amount > 0.0000001)
    .map((i) => ({ ...i, ...(round ? { purchaseAmount: Math.ceil(i.amount) } : {}) }))
    .sort((a, b) => a.department.localeCompare(b.department) || a.name.localeCompare(b.name));
}
