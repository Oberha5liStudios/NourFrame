import { describe, expect, it, vi } from 'vitest';
import { foodSchema } from '@healthos/contracts';
import { prepareFood, servingFactor, sumNutrientsStrict } from './nutrition.js';
import { FoodProviders } from './food-providers.js';

const raw = foodSchema.parse({
  name: 'Test ingredient',
  portion: '100 g',
  gramsPerServing: 100,
  state: 'raw',
  verifiedAt: '2026-01-01T00:00:00Z',
  nutrients: {
    caloriesKcal: 200,
    proteinGrams: 8,
    carbohydrateGrams: null,
    fatGrams: 3,
    fiberGrams: null,
    ironMg: 2,
  },
});
describe('Phase 2 servings and composites', () => {
  it('converts mass and US volume only against supported serving measurements', () => {
    expect(servingFactor(raw, { amount: 1, unit: 'lb' })).toBeCloseTo(4.5359237);
    expect(() => servingFactor(raw, { amount: 1, unit: 'cup' })).toThrow(/measured/);
    expect(servingFactor({ ...raw, mlPerServing: 100 }, { amount: 1, unit: 'tbsp' })).toBeCloseTo(
      0.1478676478,
    );
  });
  it('scales ingredient snapshots by yield, retains raw/cooked distinctions and missing micronutrients', () => {
    const cooked = {
      ...raw,
      state: 'cooked' as const,
      estimated: true,
      nutrients: { ...raw.nutrients, caloriesKcal: 180, ironMg: null },
    };
    const recipe = prepareFood({
      ...raw,
      kind: 'recipe',
      yieldServings: 2,
      ingredients: [
        { food: raw, quantity: { amount: 50, unit: 'g' } },
        { food: cooked, quantity: { amount: 1, unit: 'serving' } },
      ],
    });
    expect(recipe.nutrients).toMatchObject({
      caloriesKcal: 140,
      proteinGrams: 6,
      ironMg: null,
      carbohydrateGrams: null,
    });
    expect(recipe.ingredients.map((i) => i.food.state)).toEqual(['raw', 'cooked']);
    expect(recipe.estimated).toBe(true);
    expect(sumNutrientsStrict([raw.nutrients, { ...raw.nutrients, ironMg: undefined }]).ironMg).toBeNull();
  });
});
describe('food providers', () => {
  it('distinguishes disabled, missing, rate limited and failing sources', async () => {
    expect((await new FoodProviders('').search('food')).status).toBe('disabled');
    const fetcher = vi
      .fn()
      .mockResolvedValueOnce(new Response(null, { status: 404 }))
      .mockResolvedValueOnce(new Response(null, { status: 429 }));
    const p = new FoodProviders('', fetcher);
    expect(await p.barcode('12345678')).toEqual({ status: 'ok', foods: [] });
    expect((await p.barcode('12345679')).status).toBe('rate_limited');
    expect((await p.barcode('12345670')).status).toBe('rate_limited');
    expect(fetcher).toHaveBeenCalledTimes(2);
    expect(
      (await new FoodProviders('key', vi.fn().mockRejectedValue(new Error('offline'))).search('oats')).status,
    ).toBe('unavailable');
  });
  it('normalizes source units and caches repeated barcodes', async () => {
    const fetcher = vi
      .fn()
      .mockResolvedValue(
        new Response(
          JSON.stringify({
            status: 1,
            product: {
              product_name: 'Test product',
              code: '12345678',
              nutriments: { proteins_100g: 0, sodium_100g: 0.3 },
            },
          }),
        ),
      );
    const p = new FoodProviders('', fetcher);
    const [first, second] = await Promise.all([p.barcode('12345678'), p.barcode('12345678')]);
    expect(first).toEqual(second);
    expect(first.foods[0]).toMatchObject({
      source: 'openfoodfacts',
      nutrients: { proteinGrams: 0, sodiumMg: 300, caloriesKcal: null },
    });
    await p.barcode('12345678');
    expect(fetcher).toHaveBeenCalledTimes(1);
  });
});
