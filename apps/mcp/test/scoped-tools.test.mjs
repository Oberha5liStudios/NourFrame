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
