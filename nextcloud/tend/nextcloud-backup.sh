#!/bin/bash
# Made by tend. A backup of the files, the database and config.php, with Nextcloud in
# maintenance mode so that the three fit together.
#   nextcloud-backup          make one
#   nextcloud-backup --none   succeed only if the bucket has none yet
set -euo pipefail
set -a
. /etc/nextcloud-restic.env
RESTIC_CACHE_DIR=/var/cache/restic
set +a

restic cat config >/dev/null 2>&1 || restic init
if [ "${1:-}" = --none ]; then
  restic snapshots --json | jq -e 'length == 0' >/dev/null
  exit
fi

# An upgrade starts this in maintenance mode and needs it to stay on.
if ! grep -q "'maintenance' => true" /etc/nextcloud/config.php; then
  trap 'occ maintenance:mode --off' EXIT
  occ maintenance:mode --on
fi
runuser -u www-data -- pg_dump --format custom nextcloud >/srv/nextcloud/dump/nextcloud.pgdump
restic backup --quiet --tag nextcloud /srv/nextcloud/data /srv/nextcloud/dump /etc/nextcloud/config.php
if [ -n "$(trap -p EXIT)" ]; then
  trap - EXIT
  occ maintenance:mode --off
fi

restic forget --quiet --tag nextcloud --keep-within 7d --keep-weekly 4 --keep-monthly 6 --prune
