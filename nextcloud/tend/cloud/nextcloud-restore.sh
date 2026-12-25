#!/bin/bash
# Made by tend, which runs it on a machine without a Nextcloud: puts the latest backup
# in place. The code and tend.config.php are there already.
set -euo pipefail
set -a
. /etc/nextcloud-restic.env
RESTIC_CACHE_DIR=/var/cache/restic
set +a

restic restore latest --no-lock --tag nextcloud --target / --include /srv/nextcloud
runuser -u www-data -- pg_restore --clean --if-exists --no-owner --exit-on-error --dbname nextcloud \
  </srv/nextcloud/dump/nextcloud.pgdump

# Last, since a machine with a config.php counts as installed.
restic restore latest --no-lock --tag nextcloud --target / --include /etc/nextcloud/config.php
occ maintenance:mode --off
# Clients that are ahead of the backup then upload what it lacks, and delete nothing.
occ maintenance:data-fingerprint
