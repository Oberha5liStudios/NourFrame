import rateLimit from '@fastify/rate-limit';
import {AccountService,ActivityService} from '@healthos/database';
import {activityTools,type ActivityTool} from '@healthos/contracts';
import { AsyncLocalStorage } from 'node:async_hooks';
import { AccessTokenVerifier, AuthenticationError, loadEnvironment } from '@healthos/configuration';
import {
  consumePlannedMealSchema,
  createMealPlanSchema,
  dailyQuerySchema,
  progressSchemas, progressQuery, personalProgressActions,type ProgressAction, plannerSchemas, plannerScope, type PlannerAction,
  dateRangeSchema,
  logWeighInSchema,
} from '@healthos/contracts';
import {
  barcodeSchema,
  diaryDaySchema,
  diaryInputSchema,
  foodIdSchema,
  librarySearchSchema,
  providerQuerySchema,
  saveFoodSchema,
} from '@healthos/contracts';
import { createDatabase, ProgressService, PlanningService, NutritionService, PostgresHealthRepository } from '@healthos/database';
import { FoodProviders } from '@healthos/domain';
import { DomainError, HealthService, type UserContext } from '@healthos/domain';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { registerPublicPing, serveMcpPost } from './mcp-http.js';
import Fastify from 'fastify';
import { z } from 'zod';
import { scopedTools } from './scoped-tools.js';
import { registerTrialExchange, trialScopes, trialTools } from './planner-trial.js';

import { chatgptClient, verifyChatgptClient } from './trial-discovery.js';

const environment = loadEnvironment();
const trialClient = process.env.NOURFRAME_TRIAL_CLIENT_ID;
const discovery = process.env.NOURFRAME_TRIAL_DISCOVERY === 'true';
if (discovery && !trialClient) throw Error('Discovery trial requires a dedicated planner client');
const permanentPlanner = process.env.NOURFRAME_DOMAIN_PLANNER === 'true' && !trialClient;
if (permanentPlanner && (environment.AUTH_DEV_BYPASS || environment.KEYCLOAK_AUDIENCE !== environment.MCP_RESOURCE_URL)) {
  throw Error('The domain planner requires a dedicated token audience');
}
const plannerOnly = Boolean(trialClient) || permanentPlanner;
const trialExpires = Number(process.env.NOURFRAME_TRIAL_EXPIRES);
if (trialClient && (!/^nourframe-trial-[0-9a-f]{32}$/.test(trialClient) || environment.AUTH_DEV_BYPASS ||
    environment.KEYCLOAK_AUDIENCE !== environment.MCP_RESOURCE_URL || !Number.isSafeInteger(trialExpires) ||
    trialExpires <= Date.now() || trialExpires > Date.now() + 60 * 60_000)) {
  throw Error('Invalid planner trial configuration');
}
const { db, close } = createDatabase(environment.DATABASE_URL);
const service = new HealthService(new PostgresHealthRepository(db));
const accounts=new AccountService(db);
const verifier = new AccessTokenVerifier(environment,subject=>accounts.status(subject),true);
const context = new AsyncLocalStorage<UserContext>();
const nutrition = new NutritionService(db);
const progress=new ProgressService(db);
const planner=new PlanningService(db);
const providers = new FoodProviders();
const domainTools = new Set([...trialTools,
  'get_user_profile', 'get_nutrition_targets', 'get_weight_history', 'log_weigh_in',
  'get_nutrition_history', 'update_planned_meal', 'remove_planned_meal', 'replace_weekly_meal_plan',
  'get_grocery_list', 'update_grocery_list', 'get_activity_history', 'get_progress_summary',
  'propose_nutrition_target_update', 'save_coaching_review',
]);
const mealGuidance = 'Give each meal a clear name, portion and short description. For home meals include measured ingredients per planned portion and step-by-step cooking or assembly instructions, including prep and cook minutes when useful. For restaurant meals set restaurant=true and give an exact order with size, sides and modifications. Include the restaurant name when known.';
const descriptions: Partial<Record<PlannerAction | ProgressAction, string>> = {
  publish_meal_plan: 'Publish an existing draft using its ID and current revision.',
  update_planned_meal: 'Edit a scheduled meal using its meal ID, meal revision, and complete meal details. Preserve existing details when editing. ' + mealGuidance,
  remove_planned_meal: 'Remove a scheduled meal using its meal ID and meal revision.',
  update_grocery_list: 'Save the full desired items array using the revision from get_grocery_list. Preserve the IDs of retained items. Omitted items are removed.',
  propose_nutrition_target_update: 'Propose one or more daily calorie, protein, carbohydrate, fat or fiber targets for mobile approval. Include the reason and targetRevision returned by get_nutrition_targets. Use 0 for initial setup. Omitted targets are preserved.',
  save_coaching_review: 'Save weekly observations and coaching recommendations for the user to review in Tamble.',
};
function createMcpServer() {
  const server = new McpServer({ name: 'healthos', title: 'Tamble', version: '0.3.0' });

  const register = scopedTools(server, () => context.getStore(), resourceMetadataUrl, trialClient ? trialTools : permanentPlanner ? domainTools : undefined);

  register(
    'create_weekly_meal_plan', 'plans:write',
    {
      title: 'Create weekly meal plan',
      description:
        'Creates the meals in the connected Tamble account. Set publish to true when the user asks to schedule or publish the plan in their Planner. For a draft, leave publish false. Reuse the idempotency key when retrying. Logging food as eaten requires a separate user action. ' + mealGuidance,
      inputSchema: createMealPlanSchema,
      annotations: { destructiveHint: false, idempotentHint: true, readOnlyHint: false },
    },
    async (ctx, input) => result(await service.createMealPlan(ctx, input)),
  );

  register(
    'get_daily_meal_plan', 'plans:read',
    {
      title: 'Get daily meal plan',
      description: 'Gets scheduled meals for one local calendar date.',
      inputSchema: dailyQuerySchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) =>
      result({
        meals: await service.getDailyMealPlan(ctx, input.date, input.timeZone),
      }),
  );

  register(
    'log_consumed_meal', 'health:write',
    {
      title: 'Log consumed planned meal',
      description:
        'After deliberate user confirmation, snapshots a planned meal into the food diary without rewriting plan history.',
      inputSchema: consumePlannedMealSchema,
      annotations: { destructiveHint: false, idempotentHint: true, readOnlyHint: false },
    },
    async (ctx, input) => result(await service.consumePlannedMeal(ctx, input)),
  );

  register('get_user_profile', 'health:read', {
    description: 'Read the connected account profile, first and latest measured weights, goal and latest body composition.',
    inputSchema: z.object({}), annotations: { readOnlyHint: true },
  }, async ctx => result(await progress.userProfile(ctx)));

  register('get_nutrition_history', 'health:read', {
    description: 'Read consumed food snapshots and logged nutrient totals for an inclusive UTC date range.',
    inputSchema: dateRangeSchema, annotations: { readOnlyHint: true },
  }, async (ctx, input) => result(await service.nutritionHistory(ctx, input.from, input.to)));

  register('replace_weekly_meal_plan', 'plans:write', {
    description: 'Create a replacement draft for the same week with publish=false first. Pass its ID and revision, the published plan ID and revision, and the first local date to replace. Only upcoming scheduled meals are replaced. Reuse mutationId on retry.',
    inputSchema: plannerSchemas.replace_future_meal_plan,
    annotations: { readOnlyHint: false, destructiveHint: true, idempotentHint: true },
  }, async (ctx, input) => result(await planner.run(ctx, 'replace_future_meal_plan', input)));

  register(
    'get_food_diary', 'health:read',
    {
      title: 'Get food diary',
      description:
        'Read actual consumed food snapshots for a date range.',
      inputSchema: dateRangeSchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) =>
      result({ entries: await service.getFoodDiary(ctx, input.from, input.to) }),
  );

  register(
    'log_weigh_in', 'health:write',
    {
      title: 'Log weigh-in',
      description: 'Records a measured body weight in kilograms.',
      inputSchema: logWeighInSchema,
      annotations: { destructiveHint: false, idempotentHint: true, readOnlyHint: false },
    },
    async (ctx, input) => result(await service.logWeighIn(ctx, input)),
  );

  register(
    'get_weight_history', 'health:read',
    {
      title: 'Get weight history',
      description: 'Read measured weights and rolling trends in kilograms for an inclusive UTC date range.',
      inputSchema: dateRangeSchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) =>
      result(await service.weightHistoryWithTrend(ctx, input.from, input.to)),
  );

  register(
    'search_foods', 'health:read',
    {
      description: 'Search the personal library and USDA FoodData Central.',
      inputSchema: providerQuerySchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) => {
      return result({
        library: await nutrition.library(ctx, { query: input.query }),
        usda: await providers.search(input.query),
      });
    },
  );
  register(
    'lookup_barcode', 'health:read',
    {
      description: 'Look up a packaged product in Open Food Facts.',
      inputSchema: barcodeSchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) => {
      return result(await providers.barcode(input.barcode));
    },
  );
  register(
    'get_food_details', 'health:read',
    {
      description: 'Read a saved food, recipe or meal.',
      inputSchema: foodIdSchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) => {
      return result(await nutrition.detail(ctx, input.id));
    },
  );
  register(
    'search_recipes', 'health:read',
    {
      description: 'Find saved recipes.',
      inputSchema: librarySearchSchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) => {
      return result(await nutrition.library(ctx, { ...input, kind: 'recipe' }));
    },
  );
  register(
    'get_saved_meals', 'health:read',
    {
      description: 'Find saved meals.',
      inputSchema: librarySearchSchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) => {
      return result(await nutrition.library(ctx, { ...input, kind: 'meal' }));
    },
  );
  register(
    'get_nutrition_summary', 'health:read',
    {
      description: 'Consumed totals and current targets for a local day.',
      inputSchema: diaryDaySchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) => {
      return result(await nutrition.day(ctx, input.date, input.timeZone));
    },
  );
  register(
    'log_food', 'health:write',
    {
      description: 'Log a confirmed portion as an immutable diary entry.',
      inputSchema: diaryInputSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (ctx, input) => {
      return result(await nutrition.log(ctx, input));
    },
  );
  register(
    'create_custom_food', 'health:write',
    {
      description: 'Save a food with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (ctx, input) => {
      if (input.food.kind !== 'food' || input.revision !== 0)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'food' } }));
    },
  );
  register(
    'update_custom_food', 'health:write',
    {
      description: 'Save a food with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (ctx, input) => {
      if (input.food.kind !== 'food' || input.revision < 1)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'food' } }));
    },
  );
  register(
    'create_recipe', 'health:write',
    {
      description: 'Save a recipe with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (ctx, input) => {
      if (input.food.kind !== 'recipe' || input.revision !== 0)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'recipe' } }));
    },
  );
  register(
    'update_recipe', 'health:write',
    {
      description: 'Save a recipe with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (ctx, input) => {
      if (input.food.kind !== 'recipe' || input.revision < 1)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'recipe' } }));
    },
  );
  register(
    'create_saved_meal', 'health:write',
    {
      description: 'Save a meal with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (ctx, input) => {
      if (input.food.kind !== 'meal' || input.revision !== 0)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'meal' } }));
    },
  );
  register(
    'get_nutrition_targets', 'health:read',
    {
      description: 'Read all active daily nutrition targets, their revision (0 before the first save), and pending proposals.',
      inputSchema: z.object({}),
      annotations: { readOnlyHint: true },
    },
    async (ctx) => result(await nutrition.targetsWithProposals(ctx)),
  );

  register(
    'get_recipe', 'health:read',
    {
      description: 'Read ingredients, yield and per-serving nutrition for a recipe.',
      inputSchema: foodIdSchema,
      annotations: { readOnlyHint: true },
    },
    async (ctx, input) => {
      const item = await nutrition.detail(ctx, input.id);
      if (item.food.kind !== 'recipe') throw new DomainError('Recipe not found', 'NOT_FOUND');
      return result(item);
    },
  );
  for(const name of Object.keys(plannerSchemas) as PlannerAction[]) {
    const read=name.startsWith('get_');
    register<unknown>(name, plannerScope(name), {description:descriptions[name] ?? name.replaceAll('_',' '),inputSchema:plannerSchemas[name],annotations:{readOnlyHint:read,idempotentHint:true,destructiveHint:name.startsWith('remove_') || name==='update_grocery_list'}},
      async(ctx,input)=>result(await planner.run(ctx,name,input)));
  }
  const activity=new ActivityService(db);
  for(const name of Object.keys(activityTools) as ActivityTool[]){
    register<unknown>(name, 'health:read', {description:name.replaceAll('_',' ')+(name==='get_walk_history' || name==='get_activity_history' ? '. Includes explicitly shared GPS walk summaries. Route coordinates are private.' : '. Includes shared Hevy training or manual check-ins.'),inputSchema:activityTools[name],annotations:{readOnlyHint:true}},async(ctx,input)=>result(await activity.read({...ctx,clientId:'assistant'},name,input)));
  }
  for(const name of Object.keys(progressSchemas) as ProgressAction[]){
    if (personalProgressActions.has(name)) continue;
    if (permanentPlanner && name === 'get_progress_summary') {
      register(name, 'health:read', {
        description: 'Read weekly intake, target adherence and measured weight through the specified local date.',
        inputSchema: progressQuery.omit({ days: true }), annotations: { readOnlyHint: true },
      }, async (ctx, input) => result(await progress.weeklySummary(ctx, input)));
      continue;
    }
    const read=name.startsWith('get_');
    register<unknown>(name, read ? 'health:read' : 'health:write', {description:descriptions[name] ?? name.replaceAll('_',' '),inputSchema:progressSchemas[name],annotations:{readOnlyHint:read,idempotentHint:true,destructiveHint:name==='delete_weigh_in'}},async(ctx,input)=>result(await progress.run({...ctx,clientId:'assistant'},name,input)));
  }
  return server;
}
const app = Fastify({ logger: { level: environment.LOG_LEVEL }, trustProxy: (_address, hop) => hop === 0, logController:new Fastify.LogController({disableRequestLogging:true}) });

await app.register(rateLimit,{max:120,timeWindow:'1 minute'});
if (discovery) await verifyChatgptClient();
if (trialClient) registerTrialExchange(app, trialClient, environment.MCP_RESOURCE_URL, environment.KEYCLOAK_ISSUER, trialExpires, discovery);
else registerPublicPing(app);
app.get('/ready',async()=>accounts.ready());
app.get('/health', async () => ({ status: 'ok' }));
const resourceMetadataUrl = new URL('/.well-known/oauth-protected-resource/mcp', environment.MCP_RESOURCE_URL).href;
const resourceScopes = trialClient ? trialScopes : ['plans:read', 'plans:write', 'health:read', 'health:write'];
const plannerChallenge = `Bearer resource_metadata="${resourceMetadataUrl}", scope="${resourceScopes.join(' ')}"`;
const resourceMetadata = async () => ({
  resource_name: 'Tamble',
  resource: environment.MCP_RESOURCE_URL,
  authorization_servers: [discovery ? new URL(environment.MCP_RESOURCE_URL).origin : environment.KEYCLOAK_ISSUER],
  scopes_supported: resourceScopes,
  bearer_methods_supported: ['header'],
});
app.get('/.well-known/oauth-protected-resource/mcp', resourceMetadata);
if (discovery) app.get('/.well-known/oauth-protected-resource', resourceMetadata);

app.all('/mcp', {
  // Challenge unauthenticated discovery probes before Fastify tries to parse their bodies.
  onRequest: async (request, reply) => {
    if (!environment.AUTH_DEV_BYPASS && !request.headers.authorization) {
      return reply.code(401).header('WWW-Authenticate', plannerChallenge)
        .header('Cache-Control', 'no-store').send({ message: 'Sign in to Tamble' });
    }
  },
}, async (request, reply) => {
  try {
    const ctx = await verifier.verify(request.headers.authorization, request.id);
    if (plannerOnly && ctx.clientId !== (trialClient || chatgptClient)) throw new AuthenticationError('Wrong planner client', 'invalid_token');
    if (request.method !== 'POST') return reply.code(405).header('Allow', 'POST').send();
    await context.run(ctx, () => serveMcpPost(createMcpServer(), request, reply, Boolean(trialClient)));
  } catch (error) {
    if (error instanceof AuthenticationError) {
      const status = error.code === 'invalid_token' ? 401 : 403;
      return reply
        .code(status)
        .header(
          'WWW-Authenticate',
          `Bearer resource_metadata="${resourceMetadataUrl}", error="${error.code}"`,
        )
        .send({ error: error.code, message: error.message });
    }
    if (error instanceof DomainError)
      return reply
        .code(error.code === 'NOT_FOUND' ? 404 : 409)
        .send({ error: error.code, message: error.message });
    throw error;
  }
});

await app.listen({ host: environment.MCP_HOST, port: environment.MCP_PORT });

function result(value: unknown) {
  const output = publicValue(value);
  return {
    content: [{ type: 'text' as const, text: JSON.stringify(output) }],
    structuredContent: output as Record<string, unknown>,
  };
}

function publicValue(value: unknown): unknown {
  if (value instanceof Date) return value.toISOString();
  if (Array.isArray(value)) return value.map(publicValue);
  if (value !== null && typeof value === 'object') {
    return Object.fromEntries(
      Object.entries(value)
        .filter(([key]) => key !== 'userSubject')
        .map(([key, entry]) => [key, publicValue(entry)]),
    );
  }
  return value;
}

async function shutdown() {
  await app.close();
  await close();
}
process.once('SIGINT', () => void shutdown());
process.once('SIGTERM', () => void shutdown());
