// Run with the realm administrator's environment on the deployment host.
import { chown, readFile, rename, writeFile } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { json } from 'node:stream/consumers';
const env = process.env;
const issuer = new URL(env.KEYCLOAK_ISSUER);
const realmPath = issuer.pathname.match(/^(.*)\/realms\/([^/]+)\/?$/);
if (
  !realmPath ||
  (issuer.protocol !== 'https:' && !['127.0.0.1', 'localhost', '[::1]'].includes(issuer.hostname))
)
  throw Error('Use the HTTPS realm issuer or loopback');
for (const name of [
  'KEYCLOAK_ADMIN',
  'KEYCLOAK_ADMIN_PASSWORD',
  'KEYCLOAK_ERASURE_CLIENT_ID',
  'KEYCLOAK_ERASURE_CLIENT_SECRET',
])
  if (!env[name]) throw Error('Missing ' + name);
const root = issuer.origin + realmPath[1],
  realm = root + '/admin/realms/' + realmPath[2];
const template = JSON.parse(
  await readFile(new URL('../infrastructure/keycloak/healthos-realm.json', import.meta.url)),
);
async function request(url, method = 'GET', data, token) {
  const form = data instanceof URLSearchParams;
  const response = await fetch(url, {
    method,
    redirect: 'error',
    signal: AbortSignal.timeout(20000),
    headers: {
      ...(token ? { authorization: 'Bearer ' + token } : {}),
      ...(data ? { 'content-type': form ? 'application/x-www-form-urlencoded' : 'application/json' } : {}),
    },
    ...(data ? { body: form ? data : JSON.stringify(data) } : {}),
  });
  if (!response.ok) {
    const error = Error('Identity configuration failed with HTTP ' + response.status);
    error.status = response.status;
    throw error;
  }
  if (response.status === 204) return;
  const body = await response.text();
  return body ? JSON.parse(body) : undefined;
}
const { access_token } = await request(
  root + '/realms/master/protocol/openid-connect/token',
  'POST',
  new URLSearchParams({
    grant_type: 'password',
    client_id: 'admin-cli',
    username: env.KEYCLOAK_ADMIN,
    password: env.KEYCLOAK_ADMIN_PASSWORD,
  }),
);
const admin = (path, method = 'GET', data) => request(realm + path, method, data, access_token);
if (['--create-planner-trial', '--create-discovery-trial', '--delete-planner-trial'].includes(process.argv[2])) {
  const [mode, id, origin, callback] = process.argv.slice(2);
  if (!/^nourframe-trial-[0-9a-f]{32}$/.test(id)) throw Error('Invalid temporary client ID');
  const find = async () => (await admin('/clients?clientId=' + id)).find(c => c.clientId === id);
  const existing = await find();
  if (mode === '--delete-planner-trial') {
    if (existing) await admin('/clients/' + existing.id, 'DELETE');
    process.exit(0);
  }
  const url = new URL(origin);
  const fixture = issuer.hostname === '127.0.0.1' && url.hostname === '127.0.0.1' && url.protocol === 'http:';
  const validCallback = mode === '--create-discovery-trial' ? callback === origin + '/oauth/callback'
    : /^https:\/\/chatgpt\.com\/(connector_platform_oauth_redirect|connector\/oauth\/[A-Za-z0-9_-]+)$/.test(callback);
  if ((!fixture && !/^https:\/\/[a-z0-9-]+\.trycloudflare\.com$/.test(origin)) || url.origin !== origin ||
      !validCallback) {
    throw Error('Use the generated tunnel origin and the exact callback copied from ChatGPT.');
  }
  if (existing) throw Error('Temporary client ID already in use');
  await admin('/clients', 'POST', {
    clientId: id, name: 'NourFrame meal planner test', enabled: false, protocol: 'openid-connect', publicClient: true,
    standardFlowEnabled: true, directAccessGrantsEnabled: false, implicitFlowEnabled: false, serviceAccountsEnabled: false,
    consentRequired: true, fullScopeAllowed: false, redirectUris: [callback],
    attributes: { 'pkce.code.challenge.method': 'S256', 'access.token.lifespan': '900', 'use.refresh.tokens': 'false' },
    defaultClientScopes: ['basic', 'profile'], optionalClientScopes: ['plans:read', 'plans:write'],
    protocolMappers: [{ name: 'Temporary planner audience', protocol: 'openid-connect', protocolMapper: 'oidc-audience-mapper',
      config: { 'included.custom.audience': origin + '/mcp', 'access.token.claim': 'true' } }],
  });
  const client = await find();
  const path = '/clients/' + client.id;
  // Some realm configurations automatically attach additional scopes during creation.
  for (const [kind, names] of [['default', ['basic', 'profile']], ['optional', ['plans:read', 'plans:write']]]) {
    const assignment = path + '/' + kind + '-client-scopes';
    const assigned = await admin(assignment);
    for (const scope of assigned) if (!names.includes(scope.name)) await admin(assignment + '/' + scope.id, 'DELETE');
    if (!names.every(name => assigned.some(s => s.name === name))) throw Error('Missing planner client scope');
  }
  await admin(path, 'PUT', { ...await admin(path), enabled: true });
  console.log('Temporary planner client ready.');
  process.exit(0);
}
async function enableAssistantRefresh(client, scopeId) {
  const path = '/clients/' + client.id;
  await admin(path + '/optional-client-scopes/' + scopeId, 'PUT');
  // Keycloak checks the user's effective offline_access role at code exchange.
  const role = await admin('/roles/offline_access');
  await admin(path + '/scope-mappings/realm', 'POST', [role]);
}
if (process.argv[2] === '--domain-planner') {
  const id = 'https://chatgpt.com/oauth/client.json';
  const callback = 'https://chatgpt.com/connector_platform_oauth_redirect';
  const published = await request(id);
  if (published.client_id !== id || !published.redirect_uris?.includes(callback) ||
      !published.token_endpoint_auth_methods_supported?.includes('none') ||
      !published.grant_types?.includes('authorization_code') || !published.response_types?.includes('code'))
    throw Error('Could not verify the ChatGPT client metadata and public PKCE callback');
  const resource = new URL(env.MCP_RESOURCE_URL);
  if (resource.protocol !== 'https:' && resource.hostname !== '127.0.0.1') throw Error('Expected an HTTPS planner resource');
  const find = async () => (await admin('/clients?clientId=' + encodeURIComponent(id))).find(c => c.clientId === id);
  const existing = await find();
  const marker = 'nourframe.managed.planner';
  if (existing && existing.attributes?.[marker] !== 'true') throw Error('The ChatGPT client ID is already assigned to another client');
  const config = {
    clientId: id, name: 'NourFrame meal planner', protocol: 'openid-connect', publicClient: true,
    standardFlowEnabled: true, directAccessGrantsEnabled: false, implicitFlowEnabled: false, serviceAccountsEnabled: false,
    consentRequired: true, fullScopeAllowed: false, redirectUris: [callback],
    attributes: { [marker]: 'true', 'pkce.code.challenge.method': 'S256', 'use.refresh.tokens': 'true' },
  };
  if (!existing) await admin('/clients', 'POST', { ...config, enabled: false });
  const client = existing ?? await find();
  const path = '/clients/' + client.id;
  const scopes = await admin('/client-scopes');
  for (const [kind, names] of [['default', ['basic']], ['optional', ['plans:read', 'plans:write', 'health:read', 'health:write', 'profile', 'offline_access']]]) {
    const url = path + '/' + kind + '-client-scopes';
    for (const scope of await admin(url)) if (!names.includes(scope.name)) await admin(url + '/' + scope.id, 'DELETE');
    for (const name of names) {
      const scope = scopes.find(s => s.name === name);
      if (!scope) throw Error('Missing client scope ' + name);
      await admin(url + '/' + scope.id, 'PUT');
    }
  }
  await enableAssistantRefresh(client, scopes.find(s => s.name === 'offline_access').id);
  const url = path + '/protocol-mappers/models';
  const mapper = { name: 'NourFrame planner audience', protocol: 'openid-connect', protocolMapper: 'oidc-audience-mapper',
    config: { 'included.custom.audience': resource.href, 'access.token.claim': 'true' } };
  const prior = (await admin(url)).find(m => m.name === mapper.name);
  if (prior) await admin(url + '/' + prior.id, 'PUT', { ...mapper, id: prior.id });
  else await admin(url, 'POST', mapper);
  await admin(path, 'PUT', { ...await admin(path), ...config, enabled: true });
  console.log('Permanent ChatGPT meal planner client ready.');
  process.exit(0);
}
async function enableNativeAccounts() {
  const [mobile] = await admin('/clients?clientId=healthos-mobile');
  const [account] = await admin('/clients?clientId=account');
  if (!mobile || !account) throw Error('Import the mobile and account clients first.');
  const name = 'nourframe-mobile-account';
  let scope = (await admin('/client-scopes')).find(s => s.name === name);
  if (!scope) {
    await admin('/client-scopes', 'POST', { name, protocol: 'openid-connect',
      attributes: { 'include.in.token.scope': 'false' },
      protocolMappers: [
        { name: 'Own account audience', protocol: 'openid-connect', protocolMapper: 'oidc-audience-mapper',
          config: { 'included.client.audience': 'account', 'access.token.claim': 'true' } },
        { name: 'Own account roles', protocol: 'openid-connect', protocolMapper: 'oidc-usermodel-client-role-mapper',
          config: { 'usermodel.clientRoleMapping.clientId': 'account', 'access.token.claim': 'true',
            'claim.name': 'resource_access.account.roles', 'jsonType.label': 'String', multivalued: 'true' } },
      ],
    });
    scope = (await admin('/client-scopes')).find(s => s.name === name);
  }
  const role = await admin('/clients/' + account.id + '/roles/manage-account');
  await admin('/client-scopes/' + scope.id + '/scope-mappings/clients/' + account.id, 'POST', [role]);
  await admin('/clients/' + mobile.id + '/default-client-scopes/' + scope.id, 'PUT');
  await admin('', 'PUT', { loginTheme: template.loginTheme });
}
if (process.argv[2] === '--enable-signup') {
  const current = await admin('');
  if (!current.smtpServer?.host || !current.smtpServer?.from)
    throw Error('Configure the realm email sender before enabling verified self-registration.');
  const action = '/authentication/required-actions/VERIFY_EMAIL';
  const verification = await admin(action);
  await admin(action, 'PUT', { ...verification, enabled: true, defaultAction: true });
  await admin('', 'PUT', { registrationAllowed: true, resetPasswordAllowed: true });
  console.log('Verified self-registration and email recovery enabled.');
  process.exit(0);
}
if (process.argv[2] === '--native-accounts') {
  await enableNativeAccounts();
  console.log('Native account management ready.');
  process.exit(0);
}
if (process.argv[2] === '--open-chatgpt-registration') {
  const components = await admin('/components?type=org.keycloak.services.clientregistration.policy.ClientRegistrationPolicy');
  const policy = components.find(c => c.subType === 'authenticated' && c.providerId === 'allowed-client-templates');
  if (!policy) throw Error('Missing authenticated client registration scope policy');
  const scopes = await admin('/client-scopes');
  const names = ['basic', 'profile', 'healthos-api-audience', 'health:read', 'health:write',
    'plans:read', 'plans:write', 'offline_access'];
  if (!names.every(name => scopes.some(s => s.name === name))) throw Error('Run identity setup first');
  // Bind new tokens to the public MCP resource and enable the subject's existing refresh role.
  const resource = new URL(env.MCP_RESOURCE_URL);
  if (resource.protocol !== 'https:' && !['localhost', '127.0.0.1'].includes(resource.hostname))
    throw Error('Use the public HTTPS MCP resource URL');
  const assistantScope = 'nourframe-chatgpt-access';
  let mapping = scopes.find(s => s.name === assistantScope);
  if (!mapping) {
    await admin('/client-scopes', 'POST', { name: assistantScope, protocol: 'openid-connect',
      attributes: { 'include.in.token.scope': 'false', 'display.on.consent.screen': 'false' } });
    mapping = (await admin('/client-scopes')).find(s => s.name === assistantScope);
  }
  const path = '/client-scopes/' + mapping.id;
  await admin(path + '/scope-mappings/realm', 'POST', [await admin('/roles/offline_access')]);
  const mappers = path + '/protocol-mappers/models';
  const audience = (await admin(mappers)).find(m => m.name === 'NourFrame MCP resource');
  const mapper = { name: 'NourFrame MCP resource', protocol: 'openid-connect', protocolMapper: 'oidc-audience-mapper',
    config: { 'included.custom.audience': resource.href, 'access.token.claim': 'true' } };
  if (!audience) await admin(mappers, 'POST', mapper);
  else await admin(mappers + '/' + audience.id, 'PUT', { ...mapper, id: audience.id });
  const allowed = policy.config['allowed-client-scopes'] ?? [];
  await admin('/components/' + policy.id, 'PUT', { ...policy, config: { ...policy.config,
    'allowed-client-scopes': [...new Set([...allowed, ...names, assistantScope])] } });
  const file = env.REGISTRATION_WINDOW_FILE ?? '/registration/window.json';
  const expiration = 3600;
  const window = await admin('/clients-initial-access', 'POST', { count: 5, expiration });
  if (!window?.token) throw Error('Keycloak did not issue a registration window');
  const temporary = file + '.' + randomUUID();
  await writeFile(temporary, JSON.stringify({ token: window.token, expiresAt: Date.now() + expiration * 1000 }),
    { mode: 0o600, flag: 'wx' });
  if (process.getuid() === 0) await chown(temporary, 1000, 1000);
  await rename(temporary, file);
  console.log('ChatGPT registration ready for one hour. Connected plugins continue working after it closes.');
  process.exit(0);
}
// Apply connection-specific settings to the pre-registered ChatGPT client.
if (process.argv.includes('--chatgpt-only')) {
  const [mode, ...options] = process.argv.slice(2);
  const [flag, callback] = options;
  const chatgptCallback = /^https:\/\/chatgpt\.com\/(?:connector_platform_oauth_redirect|connector\/oauth\/[A-Za-z0-9_-]+)$/;
  const hasExactCallback = options.length === 2 && flag === '--redirect-uri' && chatgptCallback.test(callback);
  if (mode !== '--chatgpt-only' || (options.length && !hasExactCallback)) {
    throw Error('Use --chatgpt-only, optionally followed by --redirect-uri and the exact ChatGPT callback URL.');
  }
  const [client] = await admin('/clients?clientId=healthos-mcp-client');
  const scope = (await admin('/client-scopes')).find((entry) => entry.name === 'offline_access');
  if (client?.clientId !== 'healthos-mcp-client' || !scope) {
    throw Error('Import the NourFrame realm and assistant client first');
  }
  await enableAssistantRefresh(client, scope.id);
  if (callback) {
    const path = '/clients/' + client.id;
    const current = await admin(path);
    const redirectUris = current.redirectUris ?? [];
    if (!redirectUris.includes(callback)) {
      await admin(path, 'PUT', { ...current, redirectUris: [...redirectUris, callback] });
    }
    if (!(await admin(path)).redirectUris?.includes(callback)) throw Error('Could not verify the ChatGPT callback.');
    console.log('ChatGPT callback registered and verified.');
  }
  console.log('NourFrame ChatGPT client ready.');
  process.exit(0);
}
const current = await admin('');
if (current.displayName !== template.displayName || current.displayNameHtml !== template.displayNameHtml) {
  await admin('', 'PUT', { displayName: template.displayName, displayNameHtml: template.displayNameHtml });
}
// Our login is email-only. Keep the realm's validators, permissions and other profile requirements.
const profile = await admin('/users/profile');
let changed = false;
for (const attribute of profile.attributes) {
  if (!['firstName', 'lastName'].includes(attribute.name) || !attribute.required?.roles?.includes('user')) continue;
  attribute.required.roles = attribute.required.roles.filter((role) => role !== 'user');
  if (!attribute.required.roles.length) {
    delete attribute.required.roles;
    if (!Object.keys(attribute.required).length) delete attribute.required;
  }
  changed = true;
}
if (changed) await admin('/users/profile', 'PUT', profile);
if (process.argv.includes('--sign-in-page-only')) {
  console.log('NourFrame sign-in page ready.');
  process.exit(0);
}
const clients = async (name) =>
  (await admin('/clients?clientId=' + encodeURIComponent(name))).find((c) => c.clientId === name);
const present = new Set((await admin('/client-scopes')).map((s) => s.name));
for (const scope of template.clientScopes)
  if (!present.has(scope.name)) await admin('/client-scopes', 'POST', scope);
const scopes = new Map((await admin('/client-scopes')).map((s) => [s.name, s.id]));
async function assign(client, required, optional = []) {
  for (const [type, names] of [
    ['default-client-scopes', required],
    ['optional-client-scopes', optional],
  ])
    for (const name of names)
      await admin('/clients/' + client.id + '/' + type + '/' + scopes.get(name), 'PUT');
}
const mobile = await clients('healthos-mobile'),
  assistant = await clients('healthos-mcp-client');
if (!mobile || !assistant) throw Error('Import the NourFrame realm and clients first');
await assign(mobile, ['basic', 'profile', 'healthos-api-audience'], ['offline_access']);
await enableNativeAccounts();
await assign(assistant, ['basic', 'profile', 'healthos-api-audience']);
await enableAssistantRefresh(assistant, scopes.get('offline_access'));
if (!assistant.consentRequired)
  await admin('/clients/' + assistant.id, 'PUT', { ...assistant, consentRequired: true });
const id = env.KEYCLOAK_ERASURE_CLIENT_ID;
if (['healthos-mobile', 'healthos-mcp-client', 'healthos-api', 'realm-management'].includes(id))
  throw Error('Choose a separate erasure client ID');
let client = await clients(id);
if (client && (!client.serviceAccountsEnabled || client.publicClient))
  throw Error('Erasure client ID already belongs to another client type');
const config = {
  clientId: id,
  protocol: 'openid-connect',
  clientAuthenticatorType: 'client-secret',
  publicClient: false,
  standardFlowEnabled: false,
  directAccessGrantsEnabled: false,
  serviceAccountsEnabled: true,
  fullScopeAllowed: false,
  secret: env.KEYCLOAK_ERASURE_CLIENT_SECRET,
};
if (client) await admin('/clients/' + client.id, 'PUT', { ...client, ...config });
else await admin('/clients', 'POST', config);
client = await clients(id);
await assign(client, ['basic', 'roles']);
const management = await clients('realm-management'),
  role = await admin('/clients/' + management.id + '/roles/manage-users');
const service = await admin('/clients/' + client.id + '/service-account-user');
await admin('/users/' + service.id + '/role-mappings/clients/' + management.id, 'POST', [role]);
await admin('/clients/' + client.id + '/scope-mappings/clients/' + management.id, 'POST', [role]);
console.log('Configured mobile identity, assistant consent and the dedicated erasure client.');

if (process.argv.includes('--create-mobile-user')) {
  const { email, password } = await json(process.stdin);
  if (typeof email !== 'string' || !email.trim() || typeof password !== 'string' || !password)
    throw Error('Enter an email and password for the mobile account.');
  try {
    await admin('/users', 'POST', {
      username: email, email, enabled: true,
      credentials: [{ type: 'password', value: password, temporary: false }],
    });
    console.log('NourFrame login ready.');
  } catch (error) {
    if (error.status === 409) throw Error('That email or username already exists. Its password was preserved.');
    throw error;
  }
}
