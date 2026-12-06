import test from 'node:test';
import assert from 'node:assert/strict';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { InMemoryTransport } from '@modelcontextprotocol/sdk/inMemory.js';
import { z } from 'zod';
import { scopedTools } from '../dist/scoped-tools.js';

test('tools disclose their OAuth scopes and pass only the verified account to the operation', async t => {
  const server = new McpServer({ name: 'test', version: '1' });
  const client = new Client({ name: 'test-client', version: '1' });
  const metadata = 'https://example.test/.well-known/oauth-protected-resource/mcp';
  let user = { subject: 'alice', scopes: new Set(['plans:read']), requestId: 'test' };
  const planned = [];
  const register = scopedTools(server, () => user, metadata);
  register('publish', 'plans:write', { description: 'Publish meal', inputSchema: z.object({}), annotations: {} },
    async ctx => { planned.push(ctx.subject); return { content: [] }; });
  const [c,s] = InMemoryTransport.createLinkedPair();
  await server.connect(s);
  await client.connect(c);
  t.after(async () => { await client.close(); await server.close(); });
  const { tools } = await client.listTools();
  assert.deepEqual(tools[0]._meta.securitySchemes, [{ type: 'oauth2', scopes: ['plans:write'] }]);
  const denied = await client.callTool({ name: 'publish', arguments: {} });
  assert.equal(denied.isError, true);
  assert.ok(denied._meta['mcp/www_authenticate'][0].includes('scope="plans:write"'));
  assert.deepEqual(planned, []);
  user = { ...user, subject: 'bob', scopes: new Set(['plans:write']) };
  await client.callTool({ name: 'publish', arguments: { userId: 'alice' } });
  assert.deepEqual(planned, ['bob']);
});

test('the trial keeps published plans with their verified owner and has no consume tool', async t => {
  const { trialTools } = await import('../dist/planner-trial.js');
  const server = new McpServer({ name: 'trial', version: '1' });
  const client = new Client({ name: 'test', version: '1' });
  let subject = 'alpha';
  const plans = new Map();
  const register = scopedTools(server, () => ({ subject, scopes: new Set(['plans:read', 'plans:write', 'health:write']) }),
    'https://example.test/metadata', trialTools);
  const config = { description: 'fixture', annotations: {}, inputSchema: z.object({}) };
  register('create_weekly_meal_plan', 'plans:write', config, async ctx => {
    plans.set(ctx.subject, 'test dinner'); return { content: [] };
  });
  register('get_weekly_meal_plan', 'plans:read', config, async ctx => ({
    content: [{ type: 'text', text: plans.get(ctx.subject) ?? 'no plan' }],
  }));
  register('log_consumed_meal', 'health:write', config, () => { throw Error('must never be registered'); });
  const [c,s] = InMemoryTransport.createLinkedPair();
  t.after(async () => { await client.close(); await server.close(); });
  await server.connect(s);
  await client.connect(c);
  await client.callTool({ name: 'create_weekly_meal_plan', arguments: { userId: 'beta' } });
  subject = 'beta';
  const read = await client.callTool({ name: 'get_weekly_meal_plan', arguments: { userId: 'alpha' } });
  assert.equal(read.content[0].text, 'no plan');
  assert.equal(plans.get('alpha'), 'test dinner');
  assert.equal((await client.callTool({ name: 'log_consumed_meal', arguments: {} })).isError, true);
});
