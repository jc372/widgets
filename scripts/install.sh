#!/bin/bash
# Install or upgrade widgets into the current user's Plasma.
#   scripts/install.sh           install/upgrade every widget (a copy, via kpackagetool6)
#   scripts/install.sh --link    symlink them instead, for development: edits in the repo go live
#                                after restarting plasmashell
#   scripts/install.sh agents    only the named widget(s)
set -euo pipefail
cd "$(dirname "$0")/.."

link=false
if [[ ${1:-} == --link ]]; then link=true; shift; fi
names=("$@")
((${#names[@]})) || mapfile -t names < <(ls plasmoids)

dest="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids"
mkdir -p "$dest"
for name in "${names[@]}"; do
  dir="plasmoids/$name"
  id=$(jq -r .KPlugin.Id "$dir/metadata.json")
  if $link; then
    if [[ -e $dest/$id && ! -L $dest/$id ]]; then
      echo "$dest/$id is an installed copy; remove it first: kpackagetool6 -t Plasma/Applet -r $id" >&2
      exit 1
    fi
    ln -sfn "$PWD/$dir" "$dest/$id"
    echo "linked $id -> $PWD/$dir"
  elif [[ -L $dest/$id ]]; then
    echo "$dest/$id is a dev symlink; remove it first to install a copy" >&2
    exit 1
  elif kpackagetool6 -t Plasma/Applet -l | grep -qx "$id"; then
    kpackagetool6 -t Plasma/Applet -u "$dir"
  else
    kpackagetool6 -t Plasma/Applet -i "$dir"
  fi
done
echo "Restart the panel to load changes: systemctl --user restart plasma-plasmashell.service"
