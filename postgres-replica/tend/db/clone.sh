#!/bin/bash
# Replaces the new, empty cluster in $DATA by a copy of the primary.
set -eu
if [ -e "$DATA/postmaster.opts" ]; then
  echo "$DATA has been in use: not replacing it" >&2
  exit 1
fi

rm -rf "$DATA.new"
deadline=$((SECONDS + 300))
until pg_basebackup --host="$PRIMARY" --username=replicator --no-password \
  --slot="$SLOT" --wal-method=stream --checkpoint=fast --pgdata="$DATA.new"; do
  [ "$SECONDS" -lt "$deadline" ] || { echo "no copy from $PRIMARY within 5 minutes" >&2; exit 1; }
  sleep 3
done

touch "$DATA.new/standby.signal"
rm -rf "$DATA"
mv "$DATA.new" "$DATA"
