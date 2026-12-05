import { foodSchema, type Food, type Nutrients } from '@healthos/contracts';

const usdaKeys: Record<number, keyof Nutrients> = {
  1008: 'caloriesKcal',
  1003: 'proteinGrams',
  1004: 'fatGrams',
  1005: 'carbohydrateGrams',
  1079: 'fiberGrams',
  1258: 'saturatedFatGrams',
  2000: 'sugarGrams',
  1093: 'sodiumMg',
  1253: 'cholesterolMg',
  1087: 'calciumMg',
  1089: 'ironMg',
  1092: 'potassiumMg',
  1090: 'magnesiumMg',
  1162: 'vitaminCMg',
  1114: 'vitaminDMcg',
  1051: 'waterGrams',
  1091: 'phosphorusMg',
  1095: 'zincMg',
  1098: 'copperMg',
  1103: 'seleniumMcg',
  1101: 'manganeseMg',
  1106: 'vitaminARaeMcg',
  1109: 'vitaminEMg',
  1165: 'thiaminMg',
  1166: 'riboflavinMg',
  1167: 'niacinMg',
  1175: 'vitaminB6Mg',
  1177: 'folateMcg',
  1178: 'vitaminB12Mcg',
  1180: 'cholineMg',
  1185: 'vitaminKMcg',
};
const offKeys: Partial<Record<keyof Nutrients, [string, number]>> = {
  caloriesKcal: ['energy-kcal', 1],
  proteinGrams: ['proteins', 1],
  carbohydrateGrams: ['carbohydrates', 1],
  fatGrams: ['fat', 1],
  fiberGrams: ['fiber', 1],
  saturatedFatGrams: ['saturated-fat', 1],
  sugarGrams: ['sugars', 1],
  sodiumMg: ['sodium', 1000],
  cholesterolMg: ['cholesterol', 1000],
  ironMg: ['iron', 1000],
  calciumMg: ['calcium', 1000],
  potassiumMg: ['potassium', 1000],
  magnesiumMg: ['magnesium', 1000],
  vitaminCMg: ['vitamin-c', 1000],
  vitaminDMcg: ['vitamin-d', 1000000],
  phosphorusMg: ['phosphorus', 1000],
  zincMg: ['zinc', 1000],
  copperMg: ['copper', 1000],
  seleniumMcg: ['selenium', 1000000],
  manganeseMg: ['manganese', 1000],
  vitaminEMg: ['vitamin-e', 1000],
  thiaminMg: ['vitamin-b1', 1000],
  riboflavinMg: ['vitamin-b2', 1000],
  niacinMg: ['vitamin-pp', 1000],
  vitaminB6Mg: ['vitamin-b6', 1000],
  vitaminB12Mcg: ['vitamin-b12', 1000000],
  cholineMg: ['choline', 1000],
  vitaminKMcg: ['vitamin-k', 1000000],
};
const empty = (): Nutrients => ({
  caloriesKcal: null,
  proteinGrams: null,
  carbohydrateGrams: null,
  fatGrams: null,
  fiberGrams: null,
});
type SourceResult = { status: 'ok' | 'disabled' | 'unavailable' | 'rate_limited'; foods: Food[] };
type Data = Record<string, unknown>;
const object = (v: unknown): Data => (typeof v === 'object' && v !== null ? (v as Data) : {});
const number = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) && v >= 0 ? v : null);

export class FoodProviders {
  private cache = new Map<string, { expires: number; result: SourceResult }>();
  private pending = new Map<string, Promise<SourceResult>>();
  private cooldown = new Map<string, number>();
  private calls = new Map<string, number[]>();
  constructor(
    private readonly apiKey = process.env.USDA_API_KEY,
    private readonly request = fetch,
  ) {}

  search(query: string): Promise<SourceResult> {
    if (!this.apiKey) return Promise.resolve({ status: 'disabled', foods: [] });
    const url = new URL('https://api.nal.usda.gov/fdc/v1/foods/search');
    url.search = new URLSearchParams({ query, pageSize: '20', api_key: this.apiKey }).toString();
    return this.lookup('usda', query.toLowerCase(), url, (body) => {
      if (!Array.isArray(body.foods)) throw new Error('Missing foods');
      return body.foods.flatMap((raw) => {
        const row = object(raw);
        if (!row.fdcId || typeof row.description !== 'string') return [];
        const nutrients = empty();
        for (const n of Array.isArray(row.foodNutrients) ? row.foodNutrients : []) {
          const key = usdaKeys[Number(n.nutrientId)];
          if (key) nutrients[key] = number(n.value);
        }
        return [
          foodSchema.parse({
            name: row.description.slice(0, 180),
            state: /\braw\b/i.test(row.description)
              ? 'raw'
              : /\b(cooked|boiled|roasted|baked)\b/i.test(row.description)
                ? 'cooked'
                : 'unspecified',
            source: 'usda',
            externalId: String(row.fdcId),
            portion: '100 g',
            gramsPerServing: 100,
            verifiedAt: new Date().toISOString(),
            nutrients,
          }),
        ];
      });
    });
  }

  barcode(code: string): Promise<SourceResult> {
    const url = new URL('https://world.openfoodfacts.org/api/v2/product/' + code + '.json');
    url.searchParams.set(
      'fields',
      'code,product_name,nutriments,nutrition_data_per,serving_quantity_unit,image_front_small_url',
    );
    return this.lookup('openfoodfacts', code, url, (body) => {
      const product = object(body.product);
      if (body.status === 0) return [];
      if (typeof product.product_name !== 'string' || !product.product_name.trim()) return [];
      const nutrients = empty();
      for (const [key, [field, multiplier]] of Object.entries(offKeys)) {
        const value = number(object(product.nutriments)[field + '_100g']);
        if (value !== null) nutrients[key as keyof Nutrients] = value * multiplier;
      }
      const liquid = product.nutrition_data_per === '100ml' || product.serving_quantity_unit === 'ml';
      return [
        foodSchema.parse({
          name: product.product_name.slice(0, 180),
          source: 'openfoodfacts',
          externalId: String(product.code ?? code),
          ...(typeof product.image_front_small_url === 'string' &&
          product.image_front_small_url.startsWith('https://images.openfoodfacts.org/')
            ? { imageUrl: product.image_front_small_url }
            : {}),
          portion: liquid ? '100 ml' : '100 g',
          gramsPerServing: liquid ? null : 100,
          mlPerServing: liquid ? 100 : null,
          verifiedAt: new Date().toISOString(),
          nutrients,
        }),
      ];
    });
  }

  private lookup(
    provider: string,
    term: string,
    url: URL,
    parse: (body: Data) => Food[],
  ): Promise<SourceResult> {
    const key = provider + ':' + term;
    const now = Date.now();
    const cached = this.cache.get(key);
    if (cached && cached.expires > now) return Promise.resolve(cached.result);
    const running = this.pending.get(key);
    if (running) return running;
    const windowMs = provider === 'usda' ? 3600000 : 60000;
    const timestamps = (this.calls.get(provider) ?? []).filter((t) => t > now - windowMs);
    if ((this.cooldown.get(provider) ?? 0) > now || timestamps.length >= (provider === 'usda' ? 900 : 90))
      return Promise.resolve({ status: 'rate_limited', foods: [] });
    this.calls.set(provider, [...timestamps, now]);
    const task = (async (): Promise<SourceResult> => {
      try {
        const response = await this.request(url, {
          signal: AbortSignal.timeout(6500),
          headers: { 'User-Agent': 'NourFrame/0.2 (personal nutrition app)' },
        });
        if (response.status === 429) {
          const seconds = Number(response.headers.get('Retry-After')) || windowMs / 1000;
          this.cooldown.set(provider, Date.now() + seconds * 1000);
          return { status: 'rate_limited', foods: [] };
        }
        if (!response.ok && !(provider === 'openfoodfacts' && response.status === 404))
          return { status: 'unavailable', foods: [] };
        const foods = response.ok ? parse(object(await response.json())) : [];
        const result: SourceResult = {
          status: 'ok',
          foods: [...new Map(foods.map((f) => [f.externalId, f])).values()],
        };
        if (this.cache.size >= 500) this.cache.delete(this.cache.keys().next().value!);
        this.cache.set(key, { expires: Date.now() + (foods.length ? 86400000 : 300000), result });
        return result;
      } catch {
        return { status: 'unavailable', foods: [] };
      }
    })().finally(() => this.pending.delete(key));
    this.pending.set(key, task);
    return task;
  }
}
