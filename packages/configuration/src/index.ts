import { createRemoteJWKSet, jwtVerify } from 'jose';
import { z } from 'zod';
import type { UserContext } from '@healthos/domain';

const booleanString = z.enum(['true', 'false']).transform((value) => value === 'true');

const environmentSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  S3_ENDPOINT:z.url().optional(), S3_BUCKET:z.string().optional(), S3_ACCESS_KEY:z.string().optional(), S3_SECRET_KEY:z.string().optional(), S3_REGION:z.string().default('us-east-1'),
  HEVY_ENCRYPTION_KEY:z.string().min(1).optional(),HEVY_CLIENT_ID:z.string().optional(),HEVY_CLIENT_SECRET:z.string().optional(),HEVY_REDIRECT_URI:z.url().optional(),
  PRIVACY_CONTACT_EMAIL:z.email().optional(),
  AUDIT_RETENTION_DAYS:z.coerce.number().int().min(1).max(3650).default(90),
  KEYCLOAK_ERASURE_CLIENT_ID:z.string().optional(), KEYCLOAK_ERASURE_CLIENT_SECRET:z.string().optional(),
  LOG_LEVEL: z.string().default('info'),
  API_HOST: z.string().default('0.0.0.0'),
  API_PORT: z.coerce.number().int().positive().default(3000),
  MCP_HOST: z.string().default('0.0.0.0'),
  MCP_PORT: z.coerce.number().int().positive().default(3001),
  DATABASE_URL: z.url(),
  REDIS_URL: z.url(),
  KEYCLOAK_ISSUER: z.url(),
  KEYCLOAK_AUDIENCE: z.string().min(1),
  MCP_RESOURCE_URL: z.url(),
  AUTH_DEV_BYPASS: booleanString.default(false),
  AUTH_DEV_USER_SUB: z.string().min(1).default('development-user'),
  CORS_ORIGINS: z.string().default('http://localhost:3000'),
});

export type Environment = z.infer<typeof environmentSchema>;

export function loadEnvironment(source: NodeJS.ProcessEnv = process.env): Environment {
  const env=environmentSchema.parse(Object.fromEntries(Object.entries(source).filter(([,value])=>value!=='')));
  if(env.NODE_ENV==='production' && (env.AUTH_DEV_BYPASS || [env.KEYCLOAK_ISSUER,env.MCP_RESOURCE_URL,...env.CORS_ORIGINS.split(',')].some(url=>new URL(url.trim()).protocol!=='https:')))throw Error('Production requires HTTPS public endpoints and token verification');
  return env;
}

export class AccessTokenVerifier {
  private readonly jwks;

  constructor(private readonly environment: Environment, private readonly accountStatus?: (subject:string)=>Promise<{closed:boolean,assistantAccess:boolean}>,private readonly assistant=false) {
    this.jwks = createRemoteJWKSet(new URL(`${environment.KEYCLOAK_ISSUER}/protocol/openid-connect/certs`));
    if (environment.NODE_ENV === 'production' && environment.AUTH_DEV_BYPASS) {
      throw new Error('AUTH_DEV_BYPASS cannot be enabled in production');
    }
  }

  async verify(authorization: string | undefined, requestId: string, requiredScopes: readonly string[] = []): Promise<UserContext> {
    if (this.environment.AUTH_DEV_BYPASS) {
      await this.guard(this.environment.AUTH_DEV_USER_SUB,'healthos-mobile');
      return {
        subject: this.environment.AUTH_DEV_USER_SUB, clientId:'healthos-mobile',
        scopes: new Set(['health:read', 'health:write', 'plans:read', 'plans:write']),
        requestId,
      };
    }
    if (!authorization?.startsWith('Bearer ')) throw new AuthenticationError('Missing bearer token', 'invalid_token');
    const token = authorization.slice('Bearer '.length);
    const { payload } = await jwtVerify(token, this.jwks, {
      issuer: this.environment.KEYCLOAK_ISSUER,
      audience: this.environment.KEYCLOAK_AUDIENCE,
      algorithms: ['RS256'],
    }).catch((error:unknown)=>{if(error instanceof Error && 'code' in error && ['ERR_JWT_EXPIRED','ERR_JWT_CLAIM_VALIDATION_FAILED','ERR_JWS_SIGNATURE_VERIFICATION_FAILED','ERR_JWS_INVALID','ERR_JWT_INVALID','ERR_JWKS_NO_MATCHING_KEY','ERR_JOSE_ALG_NOT_ALLOWED'].includes(String(error.code)))throw new AuthenticationError('Sign in again','invalid_token');throw error;});
    if (!payload.sub) throw new AuthenticationError('Token has no subject', 'invalid_token');
    const scopeClaim = typeof payload.scope === 'string' ? payload.scope.split(' ') : [];
    const scopes = new Set(scopeClaim);
    const missing = requiredScopes.filter((scope) => !scopes.has(scope));
    if (missing.length > 0) throw new AuthenticationError(`Missing scope: ${missing.join(', ')}`, 'insufficient_scope');
    await this.guard(payload.sub,payload.azp);
    return { subject: payload.sub, scopes, requestId,
      ...(scopes.has('profile') && typeof payload.name === 'string' ? {displayName: payload.name} : {}),
      ...(typeof payload.azp==='string'?{clientId:payload.azp}:{}) };
  }
  private async guard(subject:string,client:unknown){
    if(!this.accountStatus)return;
    const state=await this.accountStatus(subject);
    if(state.closed)throw new AuthenticationError('This account has been deleted.','account_closed');
    if((this.assistant || client!=='healthos-mobile') && !state.assistantAccess)throw new AuthenticationError('Assistant access is disabled.','insufficient_scope');
  }
}

export class AuthenticationError extends Error {
  constructor(message: string, readonly code: 'invalid_token' | 'insufficient_scope' | 'account_closed') {
    super(message);
    this.name = 'AuthenticationError';
  }
}

