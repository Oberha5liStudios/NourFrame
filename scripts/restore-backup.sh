#!/bin/sh
set -eu
umask 077
: "${DATABASE_URL:?Set a fresh destination database}" "${AGE_IDENTITY_FILE:?}"
[ "$#" = 1 ] && [ -f "$1" ] || { echo 'Usage: restore-backup.sh ARCHIVE' >&2; exit 2; }

rows=$(psql -d "$DATABASE_URL" -XAtv ON_ERROR_STOP=1 -c "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname !~ '^pg_' and n.nspname<>'information_schema' and c.relkind in ('r','p','v','m','S','f')")
[ "$rows" = 0 ] || { echo 'Restore requires an empty database.' >&2; exit 1; }
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
trap 'exit 1' INT TERM
age -d -i "$AGE_IDENTITY_FILE" -o "$stage/plain" "$1"
case "$1" in
*.dump.gz.age) gzip -dc "$stage/plain" > "$stage/database.dump";;
*.tar.age)
  python3 - "$stage" <<'PYTHON'
import pathlib, shutil, sys, tarfile
stage = pathlib.Path(sys.argv[1])
with tarfile.open(stage / 'plain', 'r:') as archive:
    for member in archive:
        path = pathlib.PurePosixPath(member.name)
        if path.is_absolute() or '..' in path.parts or not path.parts:
            raise SystemExit('Invalid backup path')
        if member.isfile() and path.name.startswith('._'):
            continue  # AppleDouble metadata from earlier macOS archives.
        if str(path) not in ('format', 'database.dump') and path.parts[0] != 'objects':
            raise SystemExit('Unknown backup member')
        dest = stage.joinpath(*path.parts)
        if member.isdir():
            dest.mkdir(mode=0o700, parents=True, exist_ok=True)
        elif member.isfile():
            dest.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
            with archive.extractfile(member) as source, dest.open('xb') as target:
                shutil.copyfileobj(source, target)
        else:
            raise SystemExit('Unsupported backup member')
PYTHON
  [ "$(cat "$stage/format")" = nourframe-1 ]
  if [ -n "$(find "$stage/objects" -type f -print -quit)" ]; then
    : "${RESTORE_OBJECT_DEST:?Set an empty private bucket or directory}"
    rclone lsf "$RESTORE_OBJECT_DEST" --recursive > "$stage/existing"
    [ ! -s "$stage/existing" ] || { echo 'Restore requires empty attachment storage.' >&2; exit 1; }
    rclone copy "$stage/objects" "$RESTORE_OBJECT_DEST" --immutable
    rclone check "$stage/objects" "$RESTORE_OBJECT_DEST" --download
  fi;;
*) echo 'Unknown backup format.' >&2; exit 2;;
esac
pg_restore --dbname "$DATABASE_URL" --single-transaction --exit-on-error --no-owner --no-acl "$stage/database.dump"
if [ -f "$stage/format" ]; then
  psql -d "$DATABASE_URL" -XAt -v ON_ERROR_STOP=1 -c "select encode(sha256(convert_to(user_subject,'UTF8')),'hex') || '/' || id || '/' || (value->>'sha256') from progress_entries where kind in ('photo','report')" > "$stage/manifest"
  while IFS= read -r key; do
    expected=${key##*/}
    if [ ! -f "$stage/objects/$key" ]; then echo 'Missing attachment in archive.' >&2; exit 1; fi
    actual=$(openssl dgst -sha256 -r "$stage/objects/$key")
    [ "${actual%% *}" = "$expected" ] || { echo 'Attachment digest mismatch.' >&2; exit 1; }
  done < "$stage/manifest"
fi
echo 'Restored and verified the isolated destination.'
