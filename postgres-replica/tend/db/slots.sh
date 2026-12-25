#!/bin/bash
# Makes the slots of this server the ones in $SLOTS. The primary notices that a
# replica is gone after up to 60 seconds (wal_sender_timeout), and its slot is in
# use until then. One that still is after 90 belongs to a replica that runs: then
# this fails and leaves it alone.
set -eu
sql() { psql -XqAt -v ON_ERROR_STOP=1 -c "$1"; }

have=$(sql "select slot_name from pg_replication_slots")
for slot in $SLOTS; do
  grep -qx "$slot" <<<"$have" || sql "select pg_create_physical_replication_slot('$slot', true)"
done
for slot in $have; do
  [[ " $SLOTS " = *" $slot "* ]] && continue
  for _ in {1..45}; do
    [ "$(sql "select active from pg_replication_slots where slot_name = '$slot'")" = t ] || break
    sleep 2
  done
  sql "select pg_drop_replication_slot('$slot')"
done
