#!/bin/bash
# Prepares the upgrade to $VERSION, while the old code is still there.
set -euo pipefail

installed=$(php -r 'include "/etc/nextcloud/config.php"; echo $CONFIG["version"];')
if dpkg --compare-versions "$VERSION" lt "$installed" || [ "${VERSION%%.*}" -gt $((${installed%%.*} + 1)) ]; then
  echo "Nextcloud can't go from $installed to $VERSION: only to a newer one, and by one major version at a time." >&2
  exit 1
fi

occ maintenance:mode --on
while systemctl is-active --quiet nextcloud-cron.service; do sleep 1; done
nextcloud-backup
echo "$VERSION" >/var/lib/nextcloud-upgrading
