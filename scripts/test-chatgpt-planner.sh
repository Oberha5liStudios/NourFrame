#!/usr/bin/env bash
# Run in the Droplet console. All trial containers and the temporary Keycloak client belong to this run.
set -euo pipefail
cd "$(dirname "$0")/.."
discovery=false
case "${1:-}" in
  --discover) discovery=true ;;
  '') ;;
  *) echo 'Usage: ./scripts/test-chatgpt-planner.sh [--discover]' >&2; exit 2 ;;
esac
id="nourframe-trial-$(openssl rand -hex 16)"
planner="$id-mcp"
tunnel="$id-tunnel"
export RELEASE_TAG="planner-trial-$(git rev-parse --short=12 HEAD)"
compose=(docker compose)
edge="$("${compose[@]}" ps -q caddy)"
if [[ -z "$edge" ]]; then echo 'Start the existing NourFrame deployment first.' >&2; exit 1; fi
network="$(docker inspect --format '{{range $name, $_ := .NetworkSettings.Networks}}{{$name}}{{end}}' "$edge")"
issuer="$("${compose[@]}" exec -T mcp printenv KEYCLOAK_ISSUER)"
[[ "$issuer" = https://* ]] || { echo 'Could not identify the live HTTPS issuer.' >&2; exit 1; }
# Build under a separate tag. Running production containers keep their release.
"${compose[@]}" build mcp
cloudflared=cloudflare/cloudflared:2026.12.0@sha256:cfe98613e211b393c5dd7dfd7adc4d302a16d87d7601b5f193edf343cc1e0254
docker pull "$cloudflared" >/dev/null
client_pending=0
cleanup() {
  docker rm -f "$tunnel" "$planner" >/dev/null 2>&1 || true
  if (( client_pending )); then
    "${compose[@]}" run --rm -T --no-deps identity-setup --delete-planner-trial "$id" ||
      echo "Cleanup needed: docker compose run --rm -T --no-deps identity-setup --delete-planner-trial $id" >&2
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
docker run -d --name "$tunnel" --network "$network" "$cloudflared" tunnel --no-autoupdate --protocol http2 --metrics 127.0.0.1:0 --url "http://$planner:3001" >/dev/null
origin=''
for ((i=0; i<60; i++)); do
  origin="$(docker logs "$tunnel" 2>&1 | sed -nE 's,.*(https://[a-z0-9-]+\.trycloudflare\.com)([[:space:]].*)?$,\1,p' | head -1)"
  [[ -z "$origin" ]] || break
  if [[ "$(docker inspect -f '{{.State.Running}}' "$tunnel")" != true ]]; then break; fi
  sleep 1
done
[[ -n "$origin" ]] || { echo 'Cloudflare did not assign a hostname. If it rate-limited the request, wait and rerun.' >&2; exit 1; }
deadline=$(( $(date +%s) + 2700 ))
"${compose[@]}" run -d --no-deps --name "$planner" \
  -e "NOURFRAME_TRIAL_CLIENT_ID=$id" -e "NOURFRAME_TRIAL_EXPIRES=$(( deadline * 1000 ))" \
  -e "NOURFRAME_TRIAL_DISCOVERY=$discovery" -e MCP_PORT=3001 -e MCP_HOST=0.0.0.0 \
  -e "KEYCLOAK_ISSUER=$issuer" -e "KEYCLOAK_AUDIENCE=$origin/mcp" -e "MCP_RESOURCE_URL=$origin/mcp" mcp >/dev/null
# Check the external path without a token. A challenge is the expected response.
status=''
for ((i=0; i<20; i++)); do
  status="$(curl -s --max-time 5 -o /dev/null -w '%{http_code}' -X POST "$origin/mcp")" || true
  [[ "$status" != 401 ]] || break
  sleep 2
done
[[ "$status" = 401 ]] || { echo "The temporary MCP endpoint did not return its OAuth challenge (HTTP $status)." >&2; exit 1; }
status="$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' --data '' "$origin/oauth/token")"
[[ "$status" = 400 ]] || { echo "The tunnel token route failed its empty-request check (HTTP $status)." >&2; exit 1; }
if [[ "$discovery" = true ]]; then
  python3 - "$origin" <<'PYTHON'
import json, sys, urllib.request
from urllib.error import HTTPError
origin = sys.argv[1]
resource = origin + "/mcp"
try:
    urllib.request.urlopen(urllib.request.Request(resource, method="POST"), timeout=15)
except HTTPError as err:
    challenge = err.headers.get("WWW-Authenticate", "")
    if err.code != 401 or 'resource_metadata="' + origin + '/.well-known/oauth-protected-resource/mcp"' not in challenge:
        sys.exit("Missing public OAuth challenge")
else:
    sys.exit("The planner must require authorization")
def document(path):
    with urllib.request.urlopen(origin + path, timeout=15) as response:
        return json.load(response)
for suffix in ["", "/mcp"]:
    meta = document("/.well-known/oauth-protected-resource" + suffix)
    if meta["resource"] != resource or meta["authorization_servers"] != [origin]:
        sys.exit("The public resource or issuer does not match this trial")
auth = document("/.well-known/oauth-authorization-server")
if not (auth["issuer"] == origin and auth["authorization_endpoint"] == origin + "/oauth/authorize"
        and auth["token_endpoint"] == origin + "/oauth/token" and auth["client_id_metadata_document_supported"]
        and auth["authorization_response_iss_parameter_supported"] and "S256" in auth["code_challenge_methods_supported"]
        and "none" in auth["token_endpoint_auth_methods_supported"]):
    sys.exit("The public OAuth discovery document does not match this trial")
PYTHON
  client_pending=1
  "${compose[@]}" run --rm -T --no-deps identity-setup --create-discovery-trial "$id" "$origin" "$origin/oauth/callback"
  echo "Public discovery verified. In a fresh ChatGPT custom MCP server, enter $origin/mcp"
  echo 'Select OAuth and Auto-discover. Choose Client Identifier Metadata Document (CIMD) if prompted.'
else
cat <<SETTINGS

Create a separate custom MCP server in ChatGPT with the following settings.
Name: NourFrame Planner Test
Connection: Server URL
Server URL: $origin/mcp
Authentication: OAuth
Registration method: User-Defined OAuth Client
Client ID: $id
Client secret: leave blank
Token endpoint auth method: None
Authorization URL: $issuer/protocol/openid-connect/auth
Token URL: $origin/oauth/token
Issuer (if shown): $issuer
Default scopes: openid plans:read plans:write

Copy the callback URL shown in THIS form. Register it below before clicking Create.
SETTINGS
remaining=$(( deadline - $(date +%s) ))
(( remaining > 0 )) && read -r -t "$remaining" -p 'Paste callback URL: ' callback || exit 1
client_pending=1
"${compose[@]}" run --rm -T --no-deps identity-setup --create-planner-trial "$id" "$origin" "$callback"
fi
echo "Finish creating the plugin and connect. Sign in at $issuer and grant meal-planning access."
if [[ "$discovery" = true ]]; then
  echo 'In a new chat select the test plugin and ask it to read back your previously published dinner.'
else
  echo 'In a new chat select NourFrame Planner Test and ask it to publish one test dinner.'
fi
echo 'Keep this console open. When finished, press Enter to show request stages and close the trial.'
remaining=$(( deadline - $(date +%s) ))
if (( remaining > 0 )); then read -r -t "$remaining" || true; fi
docker logs "$planner" 2>&1 | python3 -c 'import json,sys
for line in sys.stdin:
    try: r=json.loads(line)
    except ValueError: continue
    if r.get("trialStage") in ("mcp","resource","issuer","authorize","callback","token"): print(r["trialStage"], r.get("status"))'
