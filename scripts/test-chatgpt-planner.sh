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
# Only retry provisioning. Once a hostname is assigned, OAuth must use that same origin.
origin=''
hostname_pattern='(https://[a-z0-9-]+[.]trycloudflare[.]com)/?([[:space:]|"]|$)'
status_pattern='([Ss]tatus([ _-]?[Cc]ode)?|HTTP/[^ ]+|HTTP)[" :=]+([1-5][0-9][0-9])([^0-9]|$)'
wait_for_hostname() {
  local logs state status candidate i
  for ((i=0; i<=60; i++)); do
    # Read state first so an exited process's final error is in the log snapshot.
    state="$(docker inspect -f '{{.State.Status}} (exit {{.State.ExitCode}})' "$tunnel")" || return 2
    logs="$(docker logs --tail 120 "$tunnel" 2>&1)" || { echo 'Could not read cloudflared startup logs.' >&2; return 2; }
    if [[ "$state" = running* && "$logs" =~ $hostname_pattern ]]; then
      candidate="${BASH_REMATCH[1]}"
      if [[ "$candidate" != 'https://api.trycloudflare.com' ]]; then origin="$candidate"; return 0; fi
    fi
    if [[ "$logs" =~ $status_pattern ]]; then
      status="${BASH_REMATCH[3]}"
      echo "Cloudflare hostname request returned HTTP $status." >&2
      if [[ "$status" = 429 || "$status" = 408 || "$status" = 5?? ]]; then return 1; fi
      return 2
    fi
    if [[ "$state" != running* || "$i" = 60 ]]; then
      echo "No hostname after ${i}s. cloudflared container state: $state." >&2
      case "$logs" in
        *"no such host"*|*"server misbehaving"*) echo 'DNS lookup failed while contacting Cloudflare.' >&2 ;;
        *"x509:"*) echo 'TLS certificate verification failed while contacting Cloudflare.' >&2; return 2 ;;
        *"i/o timeout"*|*"deadline exceeded"*) echo 'The request to Cloudflare timed out.' >&2 ;;
        *"connection refused"*|*"connection reset"*) echo 'The connection to Cloudflare was refused or reset.' >&2 ;;
        *"flag provided but not defined"*|*"Incorrect Usage"*) echo 'cloudflared rejected the startup arguments.' >&2; return 2 ;;
      esac
      return 1
    fi
    sleep 1
  done
}

for attempt in 1 2 3; do
  echo "Requesting a Cloudflare hostname (attempt $attempt of 3)..."
  docker run -d --name "$tunnel" --network "$network" "$cloudflared" tunnel --no-autoupdate --protocol http2 --metrics 127.0.0.1:0 --url "http://$planner:3001" >/dev/null
  if wait_for_hostname; then break; else result=$?; fi
  if [[ "$result" != 1 || "$attempt" = 3 ]]; then
    echo 'Tunnel startup stopped before OAuth discovery.' >&2
    exit 1
  fi
  docker rm -f "$tunnel" >/dev/null
  delay=$(( 60 * attempt ))
  echo "Retrying in ${delay}s. Leave this console open."
  sleep "$delay"
done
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
