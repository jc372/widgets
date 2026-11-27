#!/bin/bash
# Build a .plasmoid file per widget into dist/, for a GitHub release or the KDE Store.
#   scripts/package.sh           every widget
#   scripts/package.sh agents    only the named widget(s)
set -euo pipefail
cd "$(dirname "$0")/.."

names=("$@")
((${#names[@]})) || mapfile -t names < <(ls plasmoids)
mkdir -p dist
for name in "${names[@]}"; do
  version=$(jq -r .KPlugin.Version "plasmoids/$name/metadata.json")
  out="$PWD/dist/$name-$version.plasmoid"
  rm -f "$out"
  (cd "plasmoids/$name" && zip -qr "$out" metadata.json contents)
  echo "$out"
done
