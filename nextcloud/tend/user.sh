#!/bin/bash
# Makes the account $ACCOUNT, or lets it in again and gives it exactly the groups in
# $WANTED, a JSON list.
set -euo pipefail

if ! now=$(occ user:info "$ACCOUNT" --output json); then
  mapfile -t groups < <(jq -nr '$ENV.WANTED | fromjson | .[] | "--group=" + .')
  occ user:add --password-from-env --display-name "$NAME" "${groups[@]}" "$ACCOUNT"
  exit
fi

occ user:enable "$ACCOUNT"
for group in $(jq -r '($ENV.WANTED | fromjson) - .groups | .[]' <<<"$now"); do
  occ group:info "$group" >/dev/null || occ group:add "$group"
  occ group:adduser "$group" "$ACCOUNT"
done
for group in $(jq -r '.groups - ($ENV.WANTED | fromjson) | .[]' <<<"$now"); do
  occ group:removeuser "$group" "$ACCOUNT"
done
