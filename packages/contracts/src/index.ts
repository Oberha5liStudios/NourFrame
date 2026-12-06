import { z } from 'zod';

export const uuidSchema = z.uuid();
export const isoInstantSchema = z.iso.datetime({ offset: true });
export const localDateSchema = z.iso.date();
export const ianaTimeZoneSchema = z.string().min(1).max(80).refine(zone => {
  try { new Intl.DateTimeFormat('en', { timeZone: zone }); return true; } catch { return false; }
}, 'Use an IANA time zone');

const nonNegativeNullable = z.number().nonnegative().nullable();

export const nutrientsSchema = z.object({
  caloriesKcal: nonNegativeNullable,
  proteinGrams: nonNegativeNullable,
  carbohydrateGrams: nonNegativeNullable,
  fatGrams: nonNegativeNullable,
  fiberGrams: nonNegativeNullable,
  saturatedFatGrams: nonNegativeNullable.optional(),
  sugarGrams: nonNegativeNullable.optional(),
  sodiumMg: nonNegativeNullable.optional(),
  cholesterolMg: nonNegativeNullable.optional(),
  calciumMg: nonNegativeNullable.optional(),
  ironMg: nonNegativeNullable.optional(),
  potassiumMg: nonNegativeNullable.optional(),
  magnesiumMg: nonNegativeNullable.optional(),
  vitaminCMg: nonNegativeNullable.optional(),
  vitaminDMcg: nonNegativeNullable.optional(),
  waterGrams: nonNegativeNullable.optional(),
  phosphorusMg: nonNegativeNullable.optional(),
  zincMg: nonNegativeNullable.optional(),
  copperMg: nonNegativeNullable.optional(),
  seleniumMcg: nonNegativeNullable.optional(),
  manganeseMg: nonNegativeNullable.optional(),
  vitaminARaeMcg: nonNegativeNullable.optional(),
  vitaminEMg: nonNegativeNullable.optional(),
  thiaminMg: nonNegativeNullable.optional(),
  riboflavinMg: nonNegativeNullable.optional(),
  niacinMg: nonNegativeNullable.optional(),
  vitaminB6Mg: nonNegativeNullable.optional(),
  folateMcg: nonNegativeNullable.optional(),
  vitaminB12Mcg: nonNegativeNullable.optional(),
  cholineMg: nonNegativeNullable.optional(),
  vitaminKMcg: nonNegativeNullable.optional(),
});

export type Nutrients = z.infer<typeof nutrientsSchema>;

export const groceryIngredientSchema = z.object({
  name: z.string().trim().min(1).max(180), amount: z.number().positive().max(1000000),
  unit: z.enum(['g','kg','oz','lb','ml','l','fl oz','cup','tbsp','tsp','each','serving']),
  state: z.enum(['unspecified','raw','cooked']).default('unspecified'),
  department: z.string().trim().min(1).max(60).default('Other'),
  excluded: z.boolean().default(false),
});
export const mealDetailsSchema = z.object({
  photoPreset: z.enum(['oats','chicken','salmon','yogurt']).optional(),
  household: z.number().positive().max(100).default(1),
  dayType: z.enum(['regular','training','rest']).default('regular'),
  restaurant: z.boolean().default(false),
  imageUrl: z.url({ protocol: /^https$/ }).optional(),
  description: z.string().trim().max(1000).optional().describe('Briefly describe the dish and its sides.'),
  instructions: z.string().trim().max(5000).optional().describe('Home meals: one actionable cooking or assembly step per line, in order. Include timing and doneness cues when relevant.'),
  prepMinutes: z.number().int().nonnegative().max(10080).optional(),
  cookMinutes: z.number().int().nonnegative().max(10080).optional(),
  restaurantName: z.string().trim().max(180).optional().describe('Restaurant name when known.'),
  orderInstructions: z.string().trim().max(1000).optional().describe('Restaurant meals: what to order, including size, sides, sauces, and requested substitutions.'),
  ingredients: z.array(groceryIngredientSchema).max(100).default([]).describe('Measured ingredients for one planned portion. Household portions are applied separately to groceries.'),
});
export type MealDetails = z.infer<typeof mealDetailsSchema>;
export type GroceryIngredient = z.infer<typeof groceryIngredientSchema>;

export const plannedMealInputSchema = z.object({
  id: uuidSchema.optional(),
  scheduledAt: isoInstantSchema,
  timeZone: ianaTimeZoneSchema,
  category: z.enum(['breakfast', 'lunch', 'dinner', 'snack', 'pre_workout', 'post_workout']),
  name: z.string().trim().min(1).max(180),
  portionDescription: z.string().trim().min(1).max(500),
  nutrients: nutrientsSchema,
  details: mealDetailsSchema.optional(),
});

export const createMealPlanSchema = z.object({
  id: uuidSchema.optional(),
  idempotencyKey: z.string().min(8).max(120),
  weekStartsOn: localDateSchema,
  timeZone: ianaTimeZoneSchema,
  title: z.string().trim().min(1).max(180),
  meals: z.array(plannedMealInputSchema).min(1).max(100),
  publish: z.boolean().default(false),
});

export const consumePlannedMealSchema = z.object({
  idempotencyKey: z.string().min(8).max(120),
  plannedMealId: uuidSchema,
  consumedAt: isoInstantSchema,
  servings: z.number().positive().max(100).default(1),
  note: z.string().trim().max(1000).optional(),
  revision: z.number().int().positive(),
});

export const logWeighInSchema = z.object({
  id: uuidSchema.optional(),
  idempotencyKey: z.string().min(8).max(120),
  measuredAt: isoInstantSchema,
  kilograms: z.number().min(20).max(700),
  note: z.string().trim().max(1000).optional(),
});

export const dateRangeSchema = z
  .object({
    from: localDateSchema,
    to: localDateSchema,
  })
  .refine((value) => value.from <= value.to, { message: 'from must be on or before to' });

export const dailyQuerySchema = z.object({
  date: localDateSchema,
  timeZone: ianaTimeZoneSchema,
});

export type CreateMealPlanInput = z.infer<typeof createMealPlanSchema>;
export type ConsumePlannedMealInput = z.infer<typeof consumePlannedMealSchema>;
export type LogWeighInInput = z.infer<typeof logWeighInSchema>;

const amount = z.number().positive().max(1000000);
export const units = z.enum(['serving', 'g', 'oz', 'lb', 'ml', 'fl oz', 'cup', 'tbsp', 'tsp']);
export const quantitySchema = z.object({ amount, unit: units });
export const foodSnapshotSchema = z.object({
  mealOrigin:z.enum(['restaurant','home']).optional(),
  name: z.string().trim().min(1).max(180),
  portion: z.string().trim().min(1).max(500),
  gramsPerServing: amount.nullable().default(null),
  mlPerServing: amount.nullable().default(null),
  state: z.enum(['unspecified', 'raw', 'cooked']).default('unspecified'),
  source: z.enum(['personal', 'usda', 'openfoodfacts']).default('personal'),
  externalId: z.string().max(100).nullable().default(null),
  verifiedAt: isoInstantSchema,
  estimated: z.boolean().default(false),
  modified: z.boolean().default(false),
  imageUrl: z.url({ protocol: /^https$/ }).optional(),
  nutrients: nutrientsSchema,
});
export type FoodSnapshot = z.infer<typeof foodSnapshotSchema>;
export const foodSchema = foodSnapshotSchema
  .extend({
    kind: z.enum(['food', 'recipe', 'meal']).default('food'),
    restaurant: z.boolean().default(false),
    favorite: z.boolean().default(false),
    description: z.string().max(1000).default(''),
    instructions: z.string().max(5000).default(''),
    prepMinutes: z.number().int().min(0).max(10080).optional(),
    cookMinutes: z.number().int().min(0).max(10080).optional(),
    tags: z.array(z.string().max(60)).max(30).default([]),
    yieldServings: amount.default(1),
    ingredients: z
      .array(
        z.object({
          food: foodSnapshotSchema,
          quantity: quantitySchema,
          substitution: z.string().max(250).optional(),
        }),
      )
      .max(100)
      .default([]),
  })
  .refine(
    (f) => (f.kind === 'food' ? !f.ingredients.length : f.ingredients.length > 0),
    'Recipes and saved meals require ingredients; single foods have none',
  );
export type Food = z.infer<typeof foodSchema>;
export const saveFoodSchema = z.object({
  id: uuidSchema,
  mutationId: uuidSchema,
  revision: z.number().int().nonnegative(),
  food: foodSchema,
});
export const diaryInputSchema = z.object({
  id: uuidSchema,
  consumedAt: isoInstantSchema,
  food: foodSnapshotSchema,
  quantity: quantitySchema,
  note: z.string().max(1000).optional(),
});
export const diaryCorrectionSchema = z.object({
  id: uuidSchema,
  mutationId: uuidSchema,
  replacement: z.object({
    food: foodSnapshotSchema,
    servings: amount,
    consumedAt: isoInstantSchema,
    note: z.string().max(1000).nullable(),
  }).nullable(),
});
export type DiaryCorrection = z.infer<typeof diaryCorrectionSchema>;
export const targetsSchema = z.object({
  mutationId: uuidSchema,
  revision: z.number().int().nonnegative(),
  targets: nutrientsSchema
    .extend({ fiberMaxGrams: nonNegativeNullable.optional() })
    .refine(
      (t) => t.fiberMaxGrams == null || (t.fiberGrams != null && t.fiberMaxGrams >= t.fiberGrams),
      'Fiber maximum must be at least the minimum.',
    ),
});
export const librarySearchSchema = z.object({
  query: z.string().trim().max(180).default(''),
  kind: z.enum(['food', 'recipe', 'meal']).optional(),
  after: uuidSchema.optional(),
});
export const providerQuerySchema = z.object({ query: z.string().trim().min(2).max(180) });
export const barcodeSchema = z.object({ barcode: z.string().regex(/^(?:\d{8}|\d{12,14})$/) });
export const foodIdSchema = z.object({ id: uuidSchema });
export const diaryDaySchema = dailyQuerySchema.extend({
  timeZone: ianaTimeZoneSchema.refine((zone) => {
    try {
      new Intl.DateTimeFormat('en', { timeZone: zone });
      return true;
    } catch {
      return false;
    }
  }, 'Invalid time zone'),
});
export type SaveFood = z.infer<typeof saveFoodSchema>;
export type DiaryInput = z.infer<typeof diaryInputSchema>;
export type SaveTargets = z.infer<typeof targetsSchema>;
export type LibraryQuery = z.infer<typeof librarySearchSchema>;

const revision = z.number().int().positive();
const mutation = z.object({ mutationId: uuidSchema, id: uuidSchema, revision });
export const groceryItemSchema = groceryIngredientSchema.extend({
  id: uuidSchema, purchased: z.boolean().default(false), staple: z.boolean().default(false),
  purchaseAmount: z.number().positive().optional(),
});
export const pantryItemSchema = groceryIngredientSchema.extend({
  id: uuidSchema, expiresOn: localDateSchema.nullable().default(null), uncertain: z.boolean().default(false),
});
export const groceryListSchema = z.object({
  title: z.string().trim().min(1).max(100), weekStartsOn: localDateSchema,
  items: z.array(groceryItemSchema).max(2000),
});
export type GroceryItem = z.infer<typeof groceryItemSchema>;
export type PantryItem = z.infer<typeof pantryItemSchema>;
export type GroceryList = z.infer<typeof groceryListSchema>;
const weekQuery = z.object({ weekStartsOn: localDateSchema });
export const plannerSchemas = {
  get_weekly_meal_plan: weekQuery,
  get_planned_nutrition_summary: weekQuery,
  get_meal_plan_adherence: weekQuery,
  get_plan_revisions: foodIdSchema,
  publish_meal_plan: mutation,
  replace_future_meal_plan: mutation.extend({previousPlanId:uuidSchema,previousRevision:revision,from:localDateSchema}),
  add_planned_meal: mutation.extend({ meal: plannedMealInputSchema }),
  update_planned_meal: mutation.extend({ meal: plannedMealInputSchema }),
  replace_planned_meal: mutation.extend({ meal: plannedMealInputSchema }),
  reschedule_planned_meal: mutation.extend({ scheduledAt: isoInstantSchema, timeZone: ianaTimeZoneSchema }),
  skip_planned_meal: mutation,
  undo_planned_consumption: mutation,
  remove_planned_meal: mutation,
  copy_weekly_meal_plan: mutation.extend({ weekStartsOn: localDateSchema, newPlanId: uuidSchema, title: z.string().trim().min(1).max(180) }),
  get_grocery_list: foodIdSchema,
  get_pantry_inventory: z.object({}),
  create_grocery_list: mutation.omit({revision:true}).extend({ list: groceryListSchema }),
  generate_grocery_list: mutation.omit({revision:true}).extend({ title: z.string().trim().min(1).max(100), planIds: z.array(uuidSchema).min(1).max(30), round: z.boolean().default(false), deductPantry: z.boolean().default(false), confirmedPantryIds: z.array(uuidSchema).max(1000).default([]) }),
  update_grocery_list: mutation.extend({
    items: groceryListSchema.shape.items.refine(items => new Set(items.map(i => i.id)).size === items.length,
      'Each shopping item must have a unique ID'),
  }),
  add_grocery_item: mutation.extend({ item: groceryItemSchema }),
  update_grocery_item: mutation.extend({ item: groceryItemSchema }),
  remove_grocery_item: mutation.extend({ itemId: uuidSchema }),
  mark_grocery_item_purchased: mutation.extend({ itemId: uuidSchema, purchased: z.boolean() }),
  update_pantry_inventory: mutation.extend({ revision: revision.min(0).or(z.literal(0)), items: z.array(pantryItemSchema).max(1000) }),
} as const;
export type PlannerAction = keyof typeof plannerSchemas;
export const pushDeviceSchema=z.object({
  installation:uuidSchema,platform:z.enum(['ios','android']),token:z.string().min(16).max(4096),
});
export const removeDeviceSchema=pushDeviceSchema.pick({installation:true});

export const plannerScope = (name:PlannerAction) => name==='undo_planned_consumption'?'health:write':name.startsWith('get_')?'plans:read':'plans:write';
export * from './progress.js';
export * from './activity.js';
export * from './wellness.js';
