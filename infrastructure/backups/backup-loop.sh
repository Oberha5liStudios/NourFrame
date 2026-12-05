#!/bin/sh
set -eu
while true; do
  if /usr/local/bin/backup-once; then
    sleep "${BACKUP_INTERVAL_SECONDS:-86400}"
  else
    echo 'Backup failed. Retrying in five minutes.' >&2
    sleep 300
  fi
done
