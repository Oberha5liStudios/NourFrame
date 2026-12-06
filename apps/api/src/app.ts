import {registerAccount} from './account.js';
import type {AccountService} from '@healthos/database';
import {registerActivity} from './activity.js';
import type {ActivityService,HevyService} from '@healthos/database';
import {progressSchemas,type ProgressAction} from '@healthos/contracts';
import type {ProgressService} from '@healthos/database';
import {registerFiles,ProgressFiles} from './progress-files.js';
import cors from '@fastify/cors';
import helmet from '@fastify/helmet';
import rateLimit from '@fastify/rate-limit';
import swagger from '@fastify/swagger';
import { AuthenticationError, AccessTokenVerifier, type Environment } from '@healthos/configuration';
import {
  consumePlannedMealSchema,
  createMealPlanSchema,
  dailyQuerySchema,
  dateRangeSchema,
  logWeighInSchema,
} from '@healthos/contracts';
import {
  barcodeSchema,
  diaryDaySchema,
  diaryCorrectionSchema,
  diaryInputSchema,
  foodIdSchema,
  librarySearchSchema,
  providerQuerySchema,
  saveFoodSchema,
  targetsSchema,
} from '@healthos/contracts';
import { plannerSchemas, plannerScope, pushDeviceSchema, removeDeviceSchema, type PlannerAction } from '@healthos/contracts';
import type { PlanningService, NutritionService } from '@healthos/database';
import { DomainError, FoodProviders, HealthService } from '@healthos/domain';
import Fastify from 'fastify';
import type { ZodType } from 'zod';

export function buildApi(
  environment: Environment,
  service: HealthService,
  verifier: AccessTokenVerifier,
  nutrition: NutritionService,
  providers = new FoodProviders(),
  planner?: PlanningService,
  progress?:ProgressService,
  activity?:ActivityService,hevy?:HevyService, accounts?:AccountService,
) {
  const app = Fastify({
    logger: { level: environment.LOG_LEVEL },
    logController: new Fastify.LogController({ disableRequestLogging: true }),
    trustProxy: (_address, hop) => hop === 0,
  });
  void app.register(helmet);
  void app.register(cors, {
    origin: environment.CORS_ORIGINS.split(',').map((origin) => origin.trim()),
    credentials: true,
  });
  void app.register(rateLimit, { max: 120, timeWindow: '1 minute' });
  void app.register(swagger, {
    openapi: {
      info: { title: 'Tamble API', version: '0.1.0' },
      components: {
        securitySchemes: {
          oidc: {
            type: 'openIdConnect',
            openIdConnectUrl: `${environment.KEYCLOAK_ISSUER}/.well-known/openid-configuration`,
          },
        },
      },
    },
  });

  void app.register(async (app) => {
    app.get('/health', { schema: { tags: ['system'] } }, async () => ({ status: 'ok' }));
    app.get('/openapi.json', async () => app.swagger());

    if(accounts)registerAccount(app,accounts,verifier,environment,ProgressFiles.configured(environment));
    app.addHook('onSend',async(req,reply)=>{if(req.url.startsWith('/v1/'))reply.header('Cache-Control','private, no-store');});
    if(activity&&hevy)registerActivity(app,verifier,activity,hevy);
    if(progress){
      registerFiles(app,progress,verifier,ProgressFiles.configured(environment));
      for(const name of Object.keys(progressSchemas) as ProgressAction[])app.post('/v1/progress/'+name,async req=>progress.run(await verifier.verify(req.headers.authorization,req.id,[name.startsWith('get_')?'health:read':'health:write']),name,req.body));
    }
    if(planner){
      app.put('/v1/planner/device',async req=>planner.registerDevice(await verifier.verify(req.headers.authorization,req.id,['plans:write']),pushDeviceSchema.parse(req.body)));
      app.delete('/v1/planner/device/:installation',async req=>planner.removeDevice(await verifier.verify(req.headers.authorization,req.id,['plans:write']),removeDeviceSchema.parse(req.params).installation));
    }
    if(planner) for(const name of Object.keys(plannerSchemas) as PlannerAction[]){
      app.post('/v1/planner/'+name,async(request)=>{
        const ctx=await verifier.verify(request.headers.authorization,request.id,[plannerScope(name)]);
        return publicValue(await planner.run(ctx,name,request.body));
      });
    }
    app.post('/v1/meal-plans', async (request, reply) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['plans:write']);
      const input = parse(createMealPlanSchema, request.body);
      return reply.code(201).send(publicValue(await service.createMealPlan(ctx, input)));
    });

    app.get('/v1/meal-plans/day', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['plans:read']);
      const query = parse(dailyQuerySchema, request.query);
      return publicValue({ meals: await service.getDailyMealPlan(ctx, query.date, query.timeZone) });
    });

    app.post('/v1/planned-meals/:id/consume', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:write']);
      const id = (request.params as { id?: string }).id;
      const body = parse(consumePlannedMealSchema.omit({ plannedMealId: true }), request.body);
      return publicValue(
        await service.consumePlannedMeal(
          ctx,
          parse(consumePlannedMealSchema, { ...body, plannedMealId: id }),
        ),
      );
    });

    app.get('/v1/food-diary', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:read']);
      const range = parse(dateRangeSchema, request.query);
      return publicValue({ entries: await service.getFoodDiary(ctx, range.from, range.to) });
    });

    app.post('/v1/weigh-ins', async (request, reply) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:write']);
      const input = parse(logWeighInSchema, request.body);
      return reply.code(201).send(publicValue(await service.logWeighIn(ctx, input)));
    });

    app.get('/v1/weigh-ins', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:read']);
      const range = parse(dateRangeSchema, request.query);
      return publicValue({ entries: await service.getWeightHistory(ctx, range.from, range.to) });
    });

    app.get('/v1/nutrition/library', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:read']);
      const input = librarySearchSchema.parse(request.query);
      return nutrition.library(ctx, input);
    });
    app.post('/v1/nutrition/library', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:write']);
      const input = saveFoodSchema.parse(request.body);
      return nutrition.save(ctx, input);
    });
    app.get('/v1/nutrition/library/:id', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:read']);
      const input = foodIdSchema.parse(request.params);
      return nutrition.detail(ctx, input.id);
    });
    app.get('/v1/nutrition/search', async (request) => {
      await verifier.verify(request.headers.authorization, request.id, ['health:read']);
      const input = providerQuerySchema.parse(request.query);
      return providers.search(input.query);
    });
    app.get('/v1/nutrition/barcode/:barcode', async (request) => {
      await verifier.verify(request.headers.authorization, request.id, ['health:read']);
      const input = barcodeSchema.parse(request.params);
      return providers.barcode(input.barcode);
    });
    app.post('/v1/nutrition/diary', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:write']);
      const input = diaryInputSchema.parse(request.body);
      return nutrition.log(ctx, input);
    });
    app.post('/v1/nutrition/diary/correct', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:write']);
      return nutrition.correctDiary(ctx, diaryCorrectionSchema.parse(request.body));
    });
    app.get('/v1/nutrition/day', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:read']);
      const input = diaryDaySchema.parse(request.query);
      return nutrition.day(ctx, input.date, input.timeZone);
    });
    app.put('/v1/nutrition/targets', async (request) => {
      const ctx = await verifier.verify(request.headers.authorization, request.id, ['health:write']);
      if(ctx.clientId!=='healthos-mobile')throw new DomainError('Confirm targets in the mobile app.','FORBIDDEN');
      const input = targetsSchema.parse(request.body);
      return nutrition.setTargets(ctx, input);
    });
    app.get('/v1/nutrition/targets', async (request) =>
      nutrition.targets(await verifier.verify(request.headers.authorization, request.id, ['health:read'])),
    );
  });
  app.setErrorHandler((error, request, reply) => {
    if (error instanceof AuthenticationError) {
      const status = error.code === 'account_closed' ? 410 : error.code === 'invalid_token' ? 401 : 403;
      return reply
        .code(status)
        .header('WWW-Authenticate', `Bearer error="${error.code}"`)
        .send({ error: error.code, message: error.message, requestId: request.id });
    }
    if (error instanceof DomainError) {
      const status =
        error.code === 'NOT_FOUND'
          ? 404
          : error.code === 'CONFLICT'
            ? 409
            : error.code === 'FORBIDDEN'
              ? 403
              : 400;
      return reply.code(status).send({ error: error.code, message: error.message, requestId: request.id });
    }
    if (error instanceof Error && error.name === 'ZodError')
      return reply.code(400).send({ error: 'VALIDATION', message: error.message, requestId: request.id });
    if(error instanceof Error && 'statusCode' in error && error.statusCode===413)return reply.code(413).send({error:'File too large'});
    if(error instanceof Error && 'statusCode' in error && error.statusCode===429)return reply.code(429).send({error:'RATE_LIMITED'});
    request.log.error({ requestId:request.id, errorType:error instanceof Error?error.name:'Error' }, 'request failed');
    return reply
      .code(500)
      .send({ error: 'INTERNAL', message: 'Internal server error', requestId: request.id });
  });

  return app;
}

function parse<T>(schema: ZodType<T>, value: unknown): T {
  return schema.parse(value);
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
