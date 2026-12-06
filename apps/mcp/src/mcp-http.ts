import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';
import type { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { z } from 'zod';

export async function serveMcpPost(server: McpServer, request: FastifyRequest, reply: FastifyReply, enableJsonResponse = false) {
  const transport = new StreamableHTTPServerTransport({ enableJsonResponse });
  await server.connect(transport);
  reply.raw.once('close', () => void server.close());
  reply.hijack();
  await transport.handleRequest(request.raw, reply.raw, request.body);
}

export function registerPublicPing(app: FastifyInstance) {
  app.all('/mcp/ping', async (request, reply) => {
    if (request.method !== 'POST') return reply.code(405).header('Allow', 'POST').send();
    const server = new McpServer({ name: 'nourframe-ping', title: 'NourFrame Ping', version: '1.0.0' });
    server.registerTool('ping', {
      title: 'Ping NourFrame',
      description: 'Check connectivity to the NourFrame server. Returns pong.',
      inputSchema: z.object({}),
      annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
      _meta: { securitySchemes: [{ type: 'noauth' }] },
    }, async () => ({ content: [{ type: 'text', text: 'pong' }] }));
    await serveMcpPost(server, request, reply);
  });
}
