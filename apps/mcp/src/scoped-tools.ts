import { AuthenticationError } from '@healthos/configuration';
import type { UserContext } from '@healthos/domain';
import type { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import type { CallToolResult, ToolAnnotations } from '@modelcontextprotocol/sdk/types.js';
import type { z } from 'zod';

export function scopedTools(server: McpServer, currentUser: () => UserContext | undefined, resourceMetadataUrl: string, allowedTools?: ReadonlySet<string>) {
  return function register<Input>(
    name: string, scope: string,
    config: { title?: string; description: string; inputSchema: z.ZodType<Input>; annotations: ToolAnnotations },
    run: (ctx: UserContext, input: Input) => Promise<CallToolResult>,
  ) {
    if (allowedTools && !allowedTools.has(name)) return;
    server.registerTool(name, {
      ...config, _meta: { securitySchemes: [{ type: 'oauth2', scopes: [scope] }] },
    }, async (input) => {
      const ctx = currentUser();
      if (!ctx) throw new AuthenticationError('Missing MCP authorization', 'invalid_token');
      if (!ctx.scopes.has(scope)) {
        const description = 'Additional NourFrame permission required';
        return {
          isError: true, content: [{ type: 'text', text: description }],
          _meta: { 'mcp/www_authenticate': [
            `Bearer resource_metadata="${resourceMetadataUrl}", scope="${scope}", error="insufficient_scope", error_description="${description}"`,
          ] },
        };
      }
      return run(ctx, input);
    });
  };
}
