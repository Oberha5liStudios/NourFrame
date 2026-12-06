#!/usr/bin/env bash
# Add the three public hostnames to NourFrame's existing Ubuntu IP deployment.
set -euo pipefail
cd "$(dirname "$0")/.."
ip_config=./infrastructure/caddy/Caddyfile.ip
domain_config=./infrastructure/caddy/Caddyfile.ip-domains
previous="$(sed -n 's/^CADDY_CONFIG_FILE=//p' .env)"
if [[ "$previous" != "$ip_config" && "$previous" != "$domain_config" ]]; then
  echo 'Expected the NourFrame IP deployment in .env. Review CADDY_CONFIG_FILE before enabling these hostnames.' >&2
  exit 1
fi
if [[ -n "${CADDY_CONFIG_FILE:-}" && "$CADDY_CONFIG_FILE" != "$previous" ]]; then
  echo 'The shell overrides CADDY_CONFIG_FILE. Unset it and rerun.' >&2
  exit 1
fi
unset CADDY_CONFIG_FILE
echo 'Validating the combined IP and hostname configuration...'
CADDY_CONFIG_FILE="$domain_config" docker compose run --rm -T --no-deps --entrypoint caddy caddy \
  validate --adapter caddyfile --config /etc/caddy/Caddyfile

if [[ "$previous" != "$domain_config" ]]; then
  sed -i "s|^CADDY_CONFIG_FILE=.*|CADDY_CONFIG_FILE=$domain_config|" .env
fi
# Compose retains the existing Caddy data volume, certificates and ACME account.
if ! docker compose up -d --no-deps caddy; then
  if [[ "$previous" != "$domain_config" ]]; then
    echo 'Restoring the previous Caddy configuration.' >&2
    sed -i "s|^CADDY_CONFIG_FILE=.*|CADDY_CONFIG_FILE=$previous|" .env
    docker compose up -d --no-deps caddy
  fi
  exit 1
fi

# Certificate issuance is asynchronous. Use the public hostnames and system CA store.
hosts=(api.nourframe.com auth.nourframe.com mcp.nourframe.com)
paths=(/ready /realms/healthos/.well-known/openid-configuration /mcp)
methods=(GET GET POST)
expected=(200 200 401)
verified=(false false false)
deadline=$((SECONDS + 180))
echo 'Waiting up to three minutes for publicly trusted HTTPS...'
while true; do
  for i in 0 1 2; do
    if [[ "${verified[i]}" = true ]]; then continue; fi
    status="$(curl --silent --max-time 5 --output /dev/null --write-out '%{http_code}' \
      --request "${methods[i]}" "https://${hosts[i]}${paths[i]}")" || status=000
    if [[ "$status" = "${expected[i]}" ]]; then
      verified[i]=true
      echo "Verified HTTPS for ${hosts[i]} (HTTP $status)."
    fi
  done
  if [[ "${verified[*]}" = 'true true true' ]]; then exit 0; fi
  if (( SECONDS >= deadline )); then break; fi
  sleep 4
done
for i in 0 1 2; do
  if [[ "${verified[i]}" = false ]]; then echo "Still waiting for HTTPS on ${hosts[i]}." >&2; fi
done
echo 'Caddy is configured. Rerun this command to check again after certificate issuance.' >&2
exit 1
