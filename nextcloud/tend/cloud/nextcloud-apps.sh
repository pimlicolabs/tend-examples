#!/bin/bash
# Made by tend. Compares the apps and their settings with /etc/nextcloud-apps.json.
#   nextcloud-apps         print "<app> <setting> <wanted value>" for each that differs,
#                          and exit 1 if any does
#   nextcloud-apps --fix   set those
set -euo pipefail

# An app can be on for some groups only: then "enabled" is a list of them.
differs=$(occ config:list --output json | jq -r --slurpfile wanted /etc/nextcloud-apps.json '
  .apps as $has | $wanted[0]
  | [to_entries[] | .key as $app | .value | to_entries[] | { app: $app, key, value }]
  | sort_by(.key != "enabled")[]
  | ($has[.app][.key] // if .key == "enabled" then "no" else null end) as $is
  | select(if .key == "enabled" and .value == "yes" then $is == "no" else $is != .value end)
  | "\(.app)\t\(.key)\t\(.value)"')
[ -n "$differs" ] || exit 0

if [ "${1:-}" != --fix ]; then
  echo "$differs"
  exit 1
fi
while IFS=$'\t' read -r app key value; do
  case $key:$value in
    enabled:yes) occ app:enable "$app" </dev/null ;;
    enabled:no) occ app:disable "$app" </dev/null ;;
    *) occ config:app:set "$app" "$key" --value "$value" </dev/null ;;
  esac
done <<<"$differs"
