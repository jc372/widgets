#!/bin/bash
# Install or upgrade the widgets for the current user, reload Plasma, and put any widget
# that isn't on a panel yet onto the first one. Safe to re-run (that's how you upgrade).
#
#   scripts/install.sh               every widget
#   scripts/install.sh agents        only the named widget(s)
#   scripts/install.sh --no-panel    install without touching the panel
#   scripts/install.sh --link        symlink instead of copying, for development: repo edits go live
#                                    after a plasmashell restart
#
# Needs only Plasma 6 (kpackagetool6, plasmashell) and jq. Everything goes in
# ~/.local/share/plasma/plasmoids, so it also works on read-only systems such as Bazzite.
set -euo pipefail
cd "$(dirname "$0")/.."

link=false panel=true names=()
for a in "$@"; do
  case $a in
    --link) link=true ;;
    --no-panel) panel=false ;;
    -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
    *) names+=("$a") ;;
  esac
done
((${#names[@]})) || mapfile -t names < <(ls plasmoids)

for cmd in kpackagetool6 jq; do
  command -v $cmd >/dev/null || { echo "install.sh: $cmd is missing (Plasma 6 and jq are required)" >&2; exit 1; }
done

dest="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids"
mkdir -p "$dest"
ids=()
for name in "${names[@]}"; do
  dir="plasmoids/$name"
  [[ -f $dir/metadata.json ]] || { echo "install.sh: no widget named $name" >&2; exit 1; }
  id=$(jq -r .KPlugin.Id "$dir/metadata.json")
  # A widget that needs something this machine doesn't have (System update needs Omarchy) is skipped.
  requires=$(jq -r '."X-JC372-Requires" // empty' "$dir/metadata.json")
  if [[ -n $requires ]] && ! command -v "$requires" >/dev/null; then
    echo "skipped    $id (needs $requires; $(jq -r .KPlugin.Name "$dir/metadata.json") is for Omarchy machines)"
    continue
  fi
  ids+=("$id")
  if $link; then
    if [[ -e $dest/$id && ! -L $dest/$id ]]; then
      echo "$dest/$id is an installed copy; remove it first: kpackagetool6 -t Plasma/Applet -r $id" >&2
      exit 1
    fi
    ln -sfn "$PWD/$dir" "$dest/$id"
    echo "linked     $id -> $PWD/$dir"
  elif [[ -L $dest/$id ]]; then
    echo "$dest/$id is a dev symlink; remove it first to install a copy" >&2
    exit 1
  elif [[ -d $dest/$id ]]; then
    kpackagetool6 -t Plasma/Applet -u "$dir" >/dev/null && echo "upgraded   $id $(jq -r .KPlugin.Version "$dir/metadata.json")"
  else
    kpackagetool6 -t Plasma/Applet -i "$dir" >/dev/null && echo "installed  $id $(jq -r .KPlugin.Version "$dir/metadata.json")"
  fi
done

# Reload Plasma so it sees new or changed widgets.
if pgrep -x plasmashell >/dev/null; then
  echo "reloading the Plasma panel…"
  if ! systemctl --user restart plasma-plasmashell.service 2>/dev/null; then
    kquitapp6 plasmashell 2>/dev/null || true
    (setsid plasmashell >/dev/null 2>&1 &)
  fi
  # Wait until Plasma answers and its panels have loaded (up to ~30 s).
  for _ in $(seq 60); do
    n=$(busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s 'print(panels().length)' 2>/dev/null | grep -oE '[0-9]+' | head -1)
    [[ ${n:-0} -gt 0 ]] && break
    sleep 0.5
  done
else
  echo "Plasma isn't running; log in to Plasma and re-run this to add the widgets to a panel."
  exit 0
fi

$panel || exit 0
# Add each widget that isn't on any panel yet to the first panel.
((${#ids[@]})) || exit 0
list=$(printf '"%s",' "${ids[@]}")
script="var ids = [${list%,}], p = panels(), out = [];
if (p.length === 0) { print('no panel'); } else {
  for (var i = 0; i < ids.length; i++) {
    var found = false;
    for (var j = 0; j < p.length; j++) { var w = p[j].widgets(); for (var k = 0; k < w.length; k++) if (w[k].type === ids[i]) found = true; }
    if (!found) {
      var added = null;
      try { added = p[0].addWidget(ids[i]); } catch (e) { out.push('could not add ' + ids[i] + ': ' + e); continue; }
      out.push(added ? 'added to panel  ' + ids[i] : 'could not add ' + ids[i] + ' (is the panel layout locked? right-click the desktop → Unlock Widgets)');
    }
    else out.push('already on a panel  ' + ids[i]);
  }
  print(out.join('\n'));
}"
if out=$(busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s "$script" 2>&1); then
  sed -E 's/^s "//; s/"$//; s/\\n/\n/g' <<<"$out"
else
  echo "Couldn't add the widgets to a panel: $out"
  echo "Add them by hand: right-click the panel → Add Widgets… → search for Agents and Power."
  exit 1
fi
