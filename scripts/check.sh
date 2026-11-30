#!/bin/bash
# Smoke-test widgets from this checkout: each loads in a standalone window (plasmawindowed) without QML
# errors or warnings in the user journal (matched by id or by repo path). Needs a running Plasma session.
#   scripts/check.sh             every widget
#   scripts/check.sh agents      only the named widget(s)
set -uo pipefail
cd "$(dirname "$0")/.."

names=("$@")
((${#names[@]})) || mapfile -t names < <(ls plasmoids)
# Load the widgets from this checkout, not whatever copy is installed: plasmawindowed finds packages
# by id under $XDG_DATA_HOME/plasma/plasmoids, so point it at a throwaway directory of links to the repo.
data=$(mktemp -d)
trap 'rm -rf "$data"' EXIT
mkdir -p "$data/plasma/plasmoids"
for name in "${names[@]}"; do
  ln -s "$PWD/plasmoids/$name" "$data/plasma/plasmoids/$(jq -r .KPlugin.Id "plasmoids/$name/metadata.json")"
done
fail=0
for name in "${names[@]}"; do
  dir="plasmoids/$name"
  id=$(jq -r .KPlugin.Id "$dir/metadata.json")
  bash -n "$dir"/contents/code/*.sh 2>/dev/null || { echo "FAIL $name: shell syntax"; fail=1; }
  since=$(date '+%Y-%m-%d %H:%M:%S')
  XDG_DATA_HOME="$data" timeout 8 plasmawindowed "$id" >/dev/null 2>&1
  sleep 1
  errors=$(journalctl --user --since "$since" --no-pager -o cat | grep -E "$id|plasmoids/$name/|qrc:/.*(Error|TypeError)" || true)
  if [[ -n $errors ]]; then
    echo "FAIL $name:"; echo "$errors" | head -20; fail=1
  else
    echo "ok   $name ($id)"
  fi
done
exit $fail
