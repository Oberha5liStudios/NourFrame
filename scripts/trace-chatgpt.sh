#!/bin/sh
# Watch one fresh connection on the single-IP deployment. Print only stage labels.
set -eu
cd "$(dirname "$0")/.."
echo 'Watching new events. Click Connect once in ChatGPT. Press Ctrl+C after the result.'
docker compose logs --tail=0 --follow --timestamps --no-color --no-log-prefix caddy keycloak |
  python3 -u -c '
import json, re, sys
for line in sys.stdin:
    timestamp, _, message = line.partition(" ")
    clock = timestamp[11:19]
    if message.startswith("{"):
        try:
            record = json.loads(message)
        except ValueError:
            continue
        stage = record.get("mcp_stage")
        if stage in {"authorize", "signin", "consent", "required_action", "token", "transport", "ping", "resource", "issuer", "registration"}:
            callback = record.get("oauth_callback")
            result = " callback=" + callback if callback in ("none", "code", "error") else ""
            status = record.get("status")
            print(f"{clock} UTC {stage} {status}{result}")
    elif "healthos-mcp-client" in message or "nourframe-chatgpt-" in message:
        event = re.search(r"\btype=\"([A-Z_]+)\"", message)
        error = re.search(r"\berror=\"([a-z_]+)\"", message)
        if event and error:
            print(clock, "UTC", event[1], error[1])
'
