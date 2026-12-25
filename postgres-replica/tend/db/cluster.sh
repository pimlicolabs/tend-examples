#!/bin/bash
# Makes the cluster and its files in /etc/postgresql. On a replica, clone.sh then
# replaces the data. The checksums are what pg_rewind needs, and find bad disks.
set -eu
if [ "$ROLE" = primary ]; then
  # Backups in the bucket mean that there was a primary before: then a new, empty
  # one is not what anybody wants.
  backups=$(runuser -u postgres -- pgbackrest --stanza=main info --output=json)
  if grep -q '"db":\[{' <<<"$backups"; then
    echo "The bucket holds backups of an earlier primary: see \"Another primary\" in the README." >&2
    exit 1
  fi
fi
pg_createcluster --encoding UTF8 --locale C.UTF-8 17 main -- --data-checksums
