#!/bin/bash
# Let $ACCOUNT in and give it exactly the groups in $WANTED, a JSON list.
set -euo pipefail

now=$(occ user:info "$ACCOUNT" --output json)
if ! jq -e '.enabled' >/dev/null <<<"$now"; then
  occ user:enable "$ACCOUNT"
fi
for group in $(jq -r '($ENV.WANTED | fromjson) - .groups | .[]' <<<"$now"); do
  occ group:info "$group" >/dev/null || occ group:add "$group"
  occ group:adduser "$group" "$ACCOUNT"
done
for group in $(jq -r '.groups - ($ENV.WANTED | fromjson) | .[]' <<<"$now"); do
  occ group:removeuser "$group" "$ACCOUNT"
done
