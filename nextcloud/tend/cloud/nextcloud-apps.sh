#!/bin/bash
# Made by tend. Compares the apps and their settings with /etc/nextcloud-apps.json.
#   nextcloud-apps         print "<app> <setting> <wanted value>" for each that differs,
#                          and exit 1 if any does
#   nextcloud-apps --fix   set those
set -euo pipefail

now=$(occ config:list --output json) || { echo "$now" | head -n 5; exit 1; }

# An app can be on for some groups only: then "enabled" is a list of them.
differs=$(jq -r --slurpfile wanted /etc/nextcloud-apps.json '
  .apps as $has | $wanted[0]
  | [to_entries[] | .key as $app | .value | to_entries[] | { app: $app, key, value }]
  | sort_by(.key != "enabled")[]
  | (if .key == "enabled" then $has[.app].enabled // "no" else $has[.app][.key] end) as $is
  | select(if .key == "enabled" and .value == "yes" then $is == "no" else $is != .value end)
  | "\(.app)\t\(.key)\t\(.value)"' <<<"$now")
[ -n "$differs" ] || exit 0

# Its background jobs go first: Nextcloud leaves them when an app is turned off, and
# then logs a warning for each, since it can't load them.
turn_off() {
  sed -n 's:.*<job>\(.*\)</job>.*:\1:p' /var/www/nextcloud/*apps/"$1"/appinfo/info.xml |
    while read -r class; do
      occ background-job:list --class "$class" --output json </dev/null | jq -r '.[].id'
    done | xargs --no-run-if-empty -n 1 occ background-job:delete --no-interaction
  occ app:disable "$1"
}

if [ "${1:-}" != --fix ]; then
  echo "$differs"
  exit 1
fi
while IFS=$'\t' read -r app key value; do
  case $key:$value in
    enabled:yes) occ app:enable "$app" </dev/null ;;
    enabled:no) turn_off "$app" </dev/null ;;
    *) occ config:app:set "$app" "$key" --value "$value" </dev/null ;;
  esac
done <<<"$differs"
