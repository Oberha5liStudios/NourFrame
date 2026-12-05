#!/bin/sh
# Application rollbacks require the previous release to support the current (additive) schema.
set -eu
umask 077
mode=${1:-deploy}
tag=${2:-$(git rev-parse --short=12 HEAD 2>/dev/null || date -u +%Y%m%dT%H%M%SZ)}
state=${DEPLOY_STATE_DIR:-.deploy}
case "$mode" in deploy|rollback) ;; *) echo 'Usage: deploy.sh [deploy|rollback] [release-tag]' >&2; exit 2;; esac
case "$tag" in ''|*[!a-zA-Z0-9_.-]*) exit 2;; esac
mkdir -p "$state"
mkdir "$state/lock" || { echo 'A deployment is already in progress.' >&2; exit 1; }
trap 'rmdir "$state/lock"' EXIT
trap 'exit 1' TERM INT
compose(){
  if docker compose version >/dev/null 2>&1; then docker compose --env-file "${ENV_FILE:-.env}" "$@";
  else docker-compose --env-file "${ENV_FILE:-.env}" "$@"; fi
}
previous=$(cat "$state/current" 2>/dev/null || true)
export RELEASE_TAG="$tag"
compose config --quiet
roll(){ compose up -d --no-build --wait --wait-timeout "${DEPLOY_TIMEOUT:-180}" api mcp worker; }
if [ "$mode" = rollback ]; then
  [ "$#" -eq 2 ] && [ -f "$state/verified-$tag" ] || { echo 'Choose a previously verified release tag.' >&2; exit 1; }
  roll
else
  [ ! -f "$state/verified-$tag" ] || { echo 'Choose a new release tag.' >&2; exit 1; }
  compose build api mcp worker backup minio
  compose up -d --wait postgres redis minio
  if [ -n "$previous" ]; then compose run --rm -T --entrypoint /usr/local/bin/backup-once backup; fi
  compose exec -T postgres sh -ec 'psql -Xq -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < infrastructure/docker/roles.sql
  compose run --rm -T --no-deps migrate
  compose run --rm -T --no-deps api node apps/api/dist/init-progress-storage.js
  if ! roll; then
    if [ -n "$previous" ]; then RELEASE_TAG="$previous";export RELEASE_TAG;roll;fi
    exit 1
  fi
  if ! compose up -d --no-build --wait --wait-timeout "${DEPLOY_TIMEOUT:-180}" caddy keycloak backup; then
    if [ -n "$previous" ]; then RELEASE_TAG="$previous";export RELEASE_TAG;roll;fi
    exit 1
  fi
  touch "$state/verified-$tag"
fi
echo "$tag" > "$state/current.tmp"
mv "$state/current.tmp" "$state/current"
printf 'Active application release %s\n' "$tag"
