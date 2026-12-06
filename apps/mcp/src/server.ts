import rateLimit from '@fastify/rate-limit';
import {AccountService,ActivityService} from '@healthos/database';
import {activityTools,type ActivityTool} from '@healthos/contracts';
import { AsyncLocalStorage } from 'node:async_hooks';
import { AccessTokenVerifier, AuthenticationError, loadEnvironment } from '@healthos/configuration';
import {
  consumePlannedMealSchema,
  createMealPlanSchema,
  dailyQuerySchema,
  progressSchemas, personalProgressActions,type ProgressAction, plannerSchemas, plannerScope, type PlannerAction,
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
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';
import Fastify from 'fastify';

const environment = loadEnvironment();
const { db, close } = createDatabase(environment.DATABASE_URL);
const service = new HealthService(new PostgresHealthRepository(db));
const accounts=new AccountService(db);
const verifier = new AccessTokenVerifier(environment,subject=>accounts.status(subject),true);
const context = new AsyncLocalStorage<UserContext>();
const nutrition = new NutritionService(db);
const progress=new ProgressService(db);
const planner=new PlanningService(db);
const providers = new FoodProviders();
function createMcpServer() {
  const server = new McpServer({ name: 'healthos', title: 'NourFrame', version: '0.3.0' });

  server.registerTool(
    'create_weekly_meal_plan',
    {
      title: 'Create weekly meal plan',
      description:
        'Creates the meals in the connected NourFrame account. Set publish to true when the user asks to schedule or publish the plan in their Planner. For a draft, leave publish false. Reuse the idempotency key when retrying. Logging food as eaten requires a separate user action.',
      inputSchema: createMealPlanSchema,
      annotations: { destructiveHint: false, idempotentHint: true, readOnlyHint: false },
    },
    async (input) => result(await service.createMealPlan(requireContext('plans:write'), input)),
  );

  server.registerTool(
    'get_daily_meal_plan',
    {
      title: 'Get daily meal plan',
      description: 'Gets scheduled meals for one local calendar date.',
      inputSchema: dailyQuerySchema,
      annotations: { readOnlyHint: true },
    },
    async (input) =>
      result({
        meals: await service.getDailyMealPlan(requireContext('plans:read'), input.date, input.timeZone),
      }),
  );

  server.registerTool(
    'log_consumed_meal',
    {
      title: 'Log consumed planned meal',
      description:
        'After deliberate user confirmation, snapshots a planned meal into the food diary without rewriting plan history.',
      inputSchema: consumePlannedMealSchema,
      annotations: { destructiveHint: false, idempotentHint: true, readOnlyHint: false },
    },
    async (input) => result(await service.consumePlannedMeal(requireContext('health:write'), input)),
  );

  server.registerTool(
    'get_food_diary',
    {
      title: 'Get food diary',
      description:
        'Returns actual consumed food snapshots for a date range; future planned meals are excluded.',
      inputSchema: dateRangeSchema,
      annotations: { readOnlyHint: true },
    },
    async (input) =>
      result({ entries: await service.getFoodDiary(requireContext('health:read'), input.from, input.to) }),
  );

  server.registerTool(
    'log_weigh_in',
    {
      title: 'Log weigh-in',
      description: 'Records a measured body weight in kilograms.',
      inputSchema: logWeighInSchema,
      annotations: { destructiveHint: false, idempotentHint: true, readOnlyHint: false },
    },
    async (input) => result(await service.logWeighIn(requireContext('health:write'), input)),
  );

  server.registerTool(
    'get_weight_history',
    {
      title: 'Get weight history',
      description: 'Returns the authenticated user’s measured weight history.',
      inputSchema: dateRangeSchema,
      annotations: { readOnlyHint: true },
    },
    async (input) =>
      result({
        entries: await service.getWeightHistory(requireContext('health:read'), input.from, input.to),
      }),
  );

  server.registerTool(
    'search_foods',
    {
      description: 'Search the personal library and USDA FoodData Central.',
      inputSchema: providerQuerySchema,
      annotations: { readOnlyHint: true },
    },
    async (input) => {
      const ctx = requireContext('health:read');
      return result({
        library: await nutrition.library(ctx, { query: input.query }),
        usda: await providers.search(input.query),
      });
    },
  );
  server.registerTool(
    'lookup_barcode',
    {
      description: 'Look up a packaged product in Open Food Facts.',
      inputSchema: barcodeSchema,
      annotations: { readOnlyHint: true },
    },
    async (input) => {
      requireContext('health:read');
      return result(await providers.barcode(input.barcode));
    },
  );
  server.registerTool(
    'get_food_details',
    {
      description: 'Read a saved food, recipe or meal.',
      inputSchema: foodIdSchema,
      annotations: { readOnlyHint: true },
    },
    async (input) => {
      const ctx = requireContext('health:read');
      return result(await nutrition.detail(ctx, input.id));
    },
  );
  server.registerTool(
    'search_recipes',
    {
      description: 'Find saved recipes.',
      inputSchema: librarySearchSchema,
      annotations: { readOnlyHint: true },
    },
    async (input) => {
      const ctx = requireContext('health:read');
      return result(await nutrition.library(ctx, { ...input, kind: 'recipe' }));
    },
  );
  server.registerTool(
    'get_saved_meals',
    {
      description: 'Find saved meals.',
      inputSchema: librarySearchSchema,
      annotations: { readOnlyHint: true },
    },
    async (input) => {
      const ctx = requireContext('health:read');
      return result(await nutrition.library(ctx, { ...input, kind: 'meal' }));
    },
  );
  server.registerTool(
    'get_nutrition_summary',
    {
      description: 'Consumed totals and current targets for a local day.',
      inputSchema: diaryDaySchema,
      annotations: { readOnlyHint: true },
    },
    async (input) => {
      const ctx = requireContext('health:read');
      return result(await nutrition.day(ctx, input.date, input.timeZone));
    },
  );
  server.registerTool(
    'log_food',
    {
      description: 'Log a confirmed portion as an immutable diary entry.',
      inputSchema: diaryInputSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (input) => {
      const ctx = requireContext('health:write');
      return result(await nutrition.log(ctx, input));
    },
  );
  server.registerTool(
    'create_custom_food',
    {
      description: 'Save a food with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (input) => {
      const ctx = requireContext('health:write');
      if (input.food.kind !== 'food' || input.revision !== 0)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'food' } }));
    },
  );
  server.registerTool(
    'update_custom_food',
    {
      description: 'Save a food with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (input) => {
      const ctx = requireContext('health:write');
      if (input.food.kind !== 'food' || input.revision < 1)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'food' } }));
    },
  );
  server.registerTool(
    'create_recipe',
    {
      description: 'Save a recipe with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (input) => {
      const ctx = requireContext('health:write');
      if (input.food.kind !== 'recipe' || input.revision !== 0)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'recipe' } }));
    },
  );
  server.registerTool(
    'update_recipe',
    {
      description: 'Save a recipe with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (input) => {
      const ctx = requireContext('health:write');
      if (input.food.kind !== 'recipe' || input.revision < 1)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'recipe' } }));
    },
  );
  server.registerTool(
    'create_saved_meal',
    {
      description: 'Save a meal with a stable mutation ID and expected revision.',
      inputSchema: saveFoodSchema,
      annotations: { readOnlyHint: false, idempotentHint: true, destructiveHint: false },
    },
    async (input) => {
      const ctx = requireContext('health:write');
      if (input.food.kind !== 'meal' || input.revision !== 0)
        throw new DomainError('Unexpected food kind or revision', 'VALIDATION');
      return result(await nutrition.save(ctx, { ...input, food: { ...input.food, kind: 'meal' } }));
    },
  );
  server.registerTool(
    'get_nutrition_targets',
    {
      description: 'Read the current personal targets.',
      inputSchema: {},
      annotations: { readOnlyHint: true },
    },
    async () => result(await nutrition.targets(requireContext('health:read'))),
  );

  server.registerTool(
    'get_recipe',
    {
      description: 'Read ingredients, yield and per-serving nutrition for a recipe.',
      inputSchema: foodIdSchema,
      annotations: { readOnlyHint: true },
    },
    async (input) => {
      const item = await nutrition.detail(requireContext('health:read'), input.id);
      if (item.food.kind !== 'recipe') throw new DomainError('Recipe not found', 'NOT_FOUND');
      return result(item);
    },
  );
  for(const name of Object.keys(plannerSchemas) as PlannerAction[]) {
    const read=name.startsWith('get_');
    server.registerTool(name,{description:name === 'publish_meal_plan' ? 'Publish an existing NourFrame draft to the phone’s Planner. Use its id and current revision from get_weekly_meal_plan.' : name.replaceAll('_',' '),inputSchema:plannerSchemas[name],annotations:{readOnlyHint:read,idempotentHint:true,destructiveHint:name.startsWith('remove_')}},
      async(input:unknown)=>result(await planner.run(requireContext(plannerScope(name)),name,input)));
  }
  const activity=new ActivityService(db);
  for(const name of Object.keys(activityTools) as ActivityTool[]){
    server.registerTool(name,{description:name.replaceAll('_',' ')+(name==='get_walk_history' || name==='get_activity_history' ? '. Includes explicitly shared GPS walk summaries. Route coordinates are private.' : '. Includes shared Hevy training or manual check-ins.'),inputSchema:activityTools[name],annotations:{readOnlyHint:true}},async(input:unknown)=>result(await activity.read({...requireContext('health:read'),clientId:'assistant'},name,input)));
  }
  for(const name of Object.keys(progressSchemas) as ProgressAction[]){
    if(personalProgressActions.has(name))continue;
    const read=name.startsWith('get_');
    server.registerTool(name,{description:name.replaceAll('_',' '),inputSchema:progressSchemas[name],annotations:{readOnlyHint:read,idempotentHint:true,destructiveHint:name==='delete_weigh_in'}},async(input:unknown)=>result(await progress.run({...requireContext(read?'health:read':'health:write'),clientId:'assistant'},name,input)));
  }
  return server;
}
const app = Fastify({ logger: { level: environment.LOG_LEVEL }, trustProxy: (_address, hop) => hop === 0, logController:new Fastify.LogController({disableRequestLogging:true}) });

await app.register(rateLimit,{max:120,timeWindow:'1 minute'});
app.get('/ready',async()=>accounts.ready());
app.get('/health', async () => ({ status: 'ok' }));
app.get('/.well-known/oauth-protected-resource/mcp', async () => ({
  resource: environment.MCP_RESOURCE_URL,
  authorization_servers: [environment.KEYCLOAK_ISSUER],
  scopes_supported: ['health:read', 'health:write', 'plans:read', 'plans:write'],
  bearer_methods_supported: ['header'],
}));

app.all('/mcp', async (request, reply) => {
  try {
    const ctx = await verifier.verify(request.headers.authorization, request.id);
    if (request.method !== 'POST') return reply.code(405).header('Allow', 'POST').send();
    const server = createMcpServer();
    const transport = new StreamableHTTPServerTransport({});
    await server.connect(transport);
    reply.raw.once('close', () => void server.close());
    reply.hijack();
    await context.run(ctx, () => transport.handleRequest(request.raw, reply.raw, request.body));
  } catch (error) {
    if (error instanceof AuthenticationError) {
      const status = error.code === 'invalid_token' ? 401 : 403;
      return reply
        .code(status)
        .header(
          'WWW-Authenticate',
          `Bearer error="${error.code}", resource_metadata="${environment.MCP_RESOURCE_URL.replace(/\/mcp$/, '')}/.well-known/oauth-protected-resource/mcp"`,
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

function requireContext(scope: string): UserContext {
  const ctx = context.getStore();
  if (!ctx) throw new AuthenticationError('No authenticated MCP request context', 'invalid_token');
  if (!ctx.scopes.has(scope)) throw new AuthenticationError(`Missing scope: ${scope}`, 'insufficient_scope');
  return ctx;
}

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
