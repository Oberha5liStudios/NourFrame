import assert from 'node:assert/strict';
import test from 'node:test';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import Fastify from 'fastify';
import { registerPublicPing } from '../dist/mcp-http.js';

test('anonymous MCP clients can discover and call only ping', async t => {
  const app = Fastify();
  registerPublicPing(app);
  const origin = await app.listen({ host: '127.0.0.1', port: 0 });
  const client = new Client({ name: 'ping-test', version: '1' });
  t.after(async () => { await client.close(); await app.close(); });
  const url = new URL('/mcp/ping', origin);
  await client.connect(new StreamableHTTPClientTransport(url));

  const { tools } = await client.listTools();
  assert.deepEqual(tools.map(tool => tool.name), ['ping']);
  assert.deepEqual(tools[0]._meta.securitySchemes, [{ type: 'noauth' }]);
  const pong = await client.callTool({ name: 'ping', arguments: {} });
  assert.deepEqual(pong.content, [{ type: 'text', text: 'pong' }]);
  for (const name of ['get_food_diary', 'create_weekly_meal_plan', 'log_consumed_meal']) {
    const denied = await client.callTool({ name, arguments: {} });
    assert.equal(denied.isError, true);
    assert.match(denied.content[0].text, /not found/);
  }
});
