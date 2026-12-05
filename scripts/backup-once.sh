#!/bin/sh
set -eu
umask 077
: "${DATABASE_URL:?}" "${BACKUP_AGE_RECIPIENT:?}"

if [ "${1:-}" = --capture ]; then
  pg_dump -d "$DATABASE_URL" -Fc --no-acl --no-owner -f "$NF_BACKUP_STAGE/database.dump"
  mkdir "$NF_BACKUP_STAGE/objects"
  if [ -n "${BACKUP_OBJECT_SOURCE:-}" ]; then
    rclone copy "$BACKUP_OBJECT_SOURCE" "$NF_BACKUP_STAGE/objects" --log-level ERROR
  else
    count=$(psql -d "$DATABASE_URL" -XAtc "select count(*) from progress_entries where kind in ('photo','report')")
    [ "$count" = 0 ] || { echo 'Private attachment storage must be included.' >&2; exit 1; }
  fi
  echo 'nourframe-1' > "$NF_BACKUP_STAGE/format"
  exit 0
fi
destination=${BACKUP_DIR:-/backups}
mkdir -p "$destination"
NF_BACKUP_STAGE=$(mktemp -d)
export NF_BACKUP_STAGE
NF_BACKUP_SCRIPT="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
export NF_BACKUP_SCRIPT
tmp=$(mktemp "$destination/.incomplete.XXXXXX")
trap 'rm -rf "$NF_BACKUP_STAGE"; rm -f "$tmp"' EXIT
trap 'exit 1' TERM INT
# Keep immutable file keys available from the DB snapshot until the copy finishes.
psql -d "$DATABASE_URL" -Xq -v ON_ERROR_STOP=1 >/dev/null <<'SQL'
SELECT pg_advisory_lock_shared(73007);
\! "$NF_BACKUP_SCRIPT" --capture
SQL
[ -f "$NF_BACKUP_STAGE/format" ] || { echo 'Backup capture failed.' >&2; exit 1; }
COPYFILE_DISABLE=1 tar -C "$NF_BACKUP_STAGE" -cf "$NF_BACKUP_STAGE/bundle.tar" format database.dump objects
age -r "$BACKUP_AGE_RECIPIENT" -o "$tmp" "$NF_BACKUP_STAGE/bundle.tar"
file="$destination/nourframe-$(date -u +%Y%m%dT%H%M%SZ)-${tmp##*.}.tar.age"
mv "$tmp" "$file"
if [ -n "${RCLONE_REMOTE:-}" ]; then rclone copyto "$file" "${RCLONE_REMOTE%/}/${file##*/}" --immutable --log-level ERROR; fi
days=${BACKUP_RETENTION_DAYS:-30}
case "$days" in ''|*[!0-9]*|0) echo 'Invalid backup retention' >&2; exit 1;; esac
find "$destination" -type f \( -name 'nourframe-*.tar.age' -o -name 'healthos-*.dump.gz.age' \) -mtime "+$days" -delete
printf '%s\n' "$file"
