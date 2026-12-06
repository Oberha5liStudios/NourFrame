// A short-lived registration window is opened by the deployment operator.
// Keycloak issues each client and handles consent, PKCE and token exchange.
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { z } from 'zod';

const callback = /^https:\/\/chatgpt\.com\/(?:connector_platform_oauth_redirect|connector\/oauth\/[A-Za-z0-9_-]+)$/;
const defaultScopes = ['basic', 'profile', 'healthos-api-audience', 'nourframe-chatgpt-access'];
const optionalScopes = ['offline_access', 'health:read', 'health:write', 'plans:read', 'plans:write'];
const requestable = new Set(['openid', 'profile', ...optionalScopes]);
const domainPlanner = process.env.NOURFRAME_DOMAIN_PLANNER === 'true';
const plannerScopes = ['openid', 'offline_access', 'plans:read', 'plans:write', 'health:read', 'health:write', 'profile'];
const clientAuthMethods = ['client_secret_basic', 'client_secret_post', 'none'];
const tokenFile = process.env.REGISTRATION_WINDOW_FILE ?? '/registration/window.json';
const realm = process.env.INTERNAL_REALM_URL ?? 'http://keycloak:8080/realms/healthos';


const registrationMetadata = z.object({
  redirect_uris: z.array(z.string().max(512).regex(callback).refine(uri => uri.trim() === uri)).min(1).max(4),
  token_endpoint_auth_method: z.enum(clientAuthMethods).default('client_secret_basic'),
  grant_types: z.array(z.enum(['authorization_code', 'refresh_token'])).max(2)
    .refine(grants => grants.includes('authorization_code')).default(['authorization_code']),
  response_types: z.tuple([z.literal('code')]).default(['code']),
  scope: z.string().max(512).refine(scope => scope.split(/\s+/).filter(Boolean).every(s => requestable.has(s))).default(''),
});

if (process.argv[2] === '--check') {
  const resource = process.env.MCP_RESOURCE_URL;
  const issuer = process.env.KEYCLOAK_ISSUER;
  const options = { redirect: 'error', signal: AbortSignal.timeout(15000) };
  const unauthorized = await fetch(resource, { ...options, method: 'POST',
    headers: { 'content-type': 'application/json', accept: 'application/json, text/event-stream' } });
  const header = unauthorized.headers.get('www-authenticate') ?? '';
  const challenge = header.match(/resource_metadata="([^"]+)"/)?.[1];
  if (unauthorized.status !== 401 || !challenge || new URL(challenge).origin !== new URL(resource).origin)
    throw Error('Check the public MCP URL and its OAuth challenge');
  const discovery = await (await fetch(challenge, options)).json();
  if (discovery.resource !== resource || !discovery.authorization_servers?.includes(issuer))
    throw Error('The protected-resource document does not match the configured public URLs');
  const issuerUrl = new URL(issuer);
  const metadataUrl = issuerUrl.origin + '/.well-known/oauth-authorization-server' + issuerUrl.pathname;
  const auth = await (await fetch(metadataUrl, options)).json();
  if (domainPlanner) {
    const oidc = await (await fetch(issuer + '/.well-known/openid-configuration', options)).json();
    if (!['plans:read', 'plans:write', 'health:read', 'health:write'].every(scope =>
      discovery.scopes_supported?.includes(scope) && auth.scopes_supported?.includes(scope)))
      throw Error('The public connector must advertise its health and planning permissions');
    if (auth.issuer !== issuer || oidc.issuer !== issuer || !auth.client_id_metadata_document_supported ||
        !auth.authorization_response_iss_parameter_supported || !oidc.authorization_response_iss_parameter_supported ||
        !auth.code_challenge_methods_supported?.includes('S256') || !auth.grant_types_supported?.includes('refresh_token') ||
        !auth.token_endpoint_auth_methods_supported?.includes('none') ||
        !['authorization_endpoint', 'token_endpoint', 'jwks_uri'].every(field =>
          auth[field] === oidc[field] && new URL(auth[field]).origin === issuerUrl.origin))
      throw Error('The public planner and Keycloak OAuth endpoints do not agree');
    console.log('Domain OAuth verified for NourFrame.');
    process.exit(0);
  }
  if (auth.issuer !== issuer || !auth.code_challenge_methods_supported?.includes('S256') ||
      !auth.scopes_supported?.every(scope => requestable.has(scope)) ||
      !clientAuthMethods.every(method => auth.token_endpoint_auth_methods_supported?.includes(method)) ||
      auth.registration_endpoint !== issuer + '/clients-registrations/openid-connect' ||
      ![auth.authorization_endpoint, auth.token_endpoint].every(url => new URL(url).origin === issuerUrl.origin))
    throw Error('Check public Keycloak discovery and its registration endpoint');
  const check = await fetch(auth.registration_endpoint, { ...options, method: 'POST',
    headers: { 'content-type': 'application/json' }, body: '{}' });
  if (check.status !== 400 || (await check.json()).error_description !== 'Expected ChatGPT registration metadata')
    throw Error('Check the public registration route in Caddy');
  if (JSON.parse(await readFile(tokenFile, 'utf8')).expiresAt <= Date.now()) throw Error('Registration window expired');
  console.log('Verified public MCP discovery, Keycloak endpoints, PKCE and the ChatGPT registration route.');
  process.exit(0);
}

export function createRegistrationServer(windowFile = tokenFile, keycloak = realm, issuer = process.env.KEYCLOAK_ISSUER, planner = domainPlanner) {
  let busy = false;
  const server = createServer(async (req, res) => {
    function reply(status, body) {
      res.writeHead(status, { 'content-type': 'application/json', 'cache-control': 'no-store' });
      res.end(JSON.stringify(body));
    }
    if (req.url === '/.well-known/oauth-authorization-server/realms/healthos' && ['GET', 'HEAD'].includes(req.method)) {
      if (!issuer) return reply(503, { error: 'issuer_unavailable' });
      // This public registration route accepts a subset of the realm's client options.
      // Keycloak remains the issuer and publishes full OIDC metadata at its own endpoint.
      const oidc = issuer + '/protocol/openid-connect';
      return reply(200, {
        issuer, authorization_endpoint: oidc + '/auth', token_endpoint: oidc + '/token',
        jwks_uri: oidc + '/certs',
        ...(planner ? { client_id_metadata_document_supported: true } : { registration_endpoint: issuer + '/clients-registrations/openid-connect' }),
        response_types_supported: ['code'], grant_types_supported: ['authorization_code', 'refresh_token'],
        code_challenge_methods_supported: ['S256'], scopes_supported: planner ? plannerScopes : [...requestable],
        token_endpoint_auth_methods_supported: planner ? ['none'] : clientAuthMethods,
        authorization_response_iss_parameter_supported: true,
      });
    }
    if (planner || req.url !== '/realms/healthos/clients-registrations/openid-connect' || req.method !== 'POST') {
      return reply(404, { error: 'not_found' });
    }
    if (req.headers['content-type']?.split(';')[0].trim() !== 'application/json') {
      return reply(415, { error: 'invalid_client_metadata' });
    }
    // Serialize consumption of the limited-use Keycloak initial access token.
    let registering = false;
    try {
      const chunks = [];
      let bytes = 0;
      for await (const data of req) {
        bytes += data.length;
        if (bytes > 16384) return reply(413, { error: 'invalid_client_metadata' });
        chunks.push(data);
      }
      let input;
      try {
        input = registrationMetadata.safeParse(JSON.parse(Buffer.concat(chunks).toString())).data;
      } catch (error) {
        if (!(error instanceof SyntaxError)) throw error;
      }
      if (!input) return reply(400, { error: 'invalid_client_metadata', error_description: 'Expected ChatGPT registration metadata' });
      if (busy) return reply(503, { error: 'temporarily_unavailable' });
      busy = true;
      registering = true;
      const { token, expiresAt } = JSON.parse(await readFile(windowFile, 'utf8'));
      if (!token || Date.now() >= expiresAt) return reply(503, { error: 'registration_closed' });
      const clientId = 'nourframe-chatgpt-' + randomUUID();
      const publicClient = input.token_endpoint_auth_method === 'none';
      const result = await fetch(keycloak + '/clients-registrations/default', {
        method: 'POST', redirect: 'error', signal: AbortSignal.timeout(10000),
        headers: { 'content-type': 'application/json', authorization: 'Bearer ' + token },
        body: JSON.stringify({
          clientId, name: 'ChatGPT for NourFrame', protocol: 'openid-connect',
          publicClient, clientAuthenticatorType: 'client-secret', standardFlowEnabled: true,
          directAccessGrantsEnabled: false, implicitFlowEnabled: false, serviceAccountsEnabled: false,
          consentRequired: true, fullScopeAllowed: false, redirectUris: input.redirect_uris,
          attributes: { 'pkce.code.challenge.method': 'S256' },
          defaultClientScopes: defaultScopes, optionalClientScopes: optionalScopes,
        }),
      });
      if (result.status !== 201) return reply(503, { error: 'registration_unavailable' });
      const client = await result.json();
      if (client.clientId !== clientId || (!publicClient && !client.secret)) throw Error();
      reply(201, { ...input, client_id: clientId, client_name: 'ChatGPT for NourFrame',
        client_id_issued_at: Math.floor(Date.now() / 1000),
        ...(!publicClient && { client_secret: client.secret, client_secret_expires_at: 0 }) });
    } catch {
      reply(503, { error: 'registration_unavailable' });
    } finally {
      if (registering) busy = false;
    }
  });
  server.requestTimeout = 15000;
  return server;
}

if (import.meta.main) createRegistrationServer().listen(Number(process.env.PORT ?? 3002), process.env.LISTEN_ADDRESS ?? '0.0.0.0');
