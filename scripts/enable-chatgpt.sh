#!/bin/sh
# Open the plugin creator's registration window on an already deployed server.
set -eu
cd "$(dirname "$0")/.."
mcp=$(docker compose ps -q mcp)
[ -n "$mcp" ] || { echo 'Start the NourFrame MCP service first.' >&2; exit 1; }
NOURFRAME_REGISTRATION_IMAGE=$(docker inspect --format '{{.Config.Image}}' "$mcp")
export NOURFRAME_REGISTRATION_IMAGE
docker compose up -d --no-deps --no-build --force-recreate chatgpt-registration
docker compose up -d --no-deps --no-build --force-recreate caddy
docker compose run --rm -T --no-deps identity-setup --open-chatgpt-registration
docker compose exec -T chatgpt-registration node /workspace/apps/mcp/chatgpt-registration.mjs --check
