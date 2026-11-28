#!/bin/bash
# Build a .plasmoid file per widget into dist/, for a GitHub release or the KDE Store.
#   scripts/package.sh           every widget plus the installer bundle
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

# Include the source packages the installer discovers from metadata.
if (($# == 0)); then
  bundle="$PWD/dist/widgets-installer.tar.gz"
  tar -czf "$bundle" --transform 's,^,widgets-installer/,' README.md LICENSE docs/PACKAGING.md docs/STATE.md docs/screenshots scripts/install.sh plasmoids
  echo "$bundle"
fi
