#!/bin/bash
# Install or upgrade the widgets for the current user, reload Plasma, and enable them in the
# system tray, where Configure System Tray → Entries sets each to Always shown, Shown when
# relevant, Always hidden or Disabled. Safe to re-run (that's how you upgrade); an entry you
# disabled stays disabled.
#
#   scripts/install.sh               pick the widgets from a checklist (in a terminal), then install
#   scripts/install.sh --all         every widget this machine can run, without asking, including
#                                    the ones that are off by default
#   scripts/install.sh agents 3      only the named or numbered widget(s), without asking
#   scripts/install.sh --list        list the widgets, numbered, with what each one does
#   scripts/install.sh --panel       put them directly on the first panel instead of the tray
#   scripts/install.sh --no-panel    install without touching the tray or panel
#   scripts/install.sh --link        symlink instead of copying, for development: repo edits go live
#                                    after a plasmashell restart
#
# Without a terminal (piped, or run by another script) it installs the default set: every widget
# this machine can run, except the ones marked off by default ("X-JC372-DefaultOff": "true") that
# aren't installed yet. Name them, or pass --all, to get those too.
# Needs only Plasma 6 (kpackagetool6, plasmashell) and jq. Widgets install to ~/.local/share/plasma/plasmoids
# and the lock-screen wallpapers in wallpapers/ to ~/.local/share/plasma/wallpapers, so it also works on
# read-only systems such as Bazzite.
set -euo pipefail
cd "$(dirname "$0")/.."

link=false panel=true place=tray all=false list_only=false args=()
for a in "$@"; do
  case $a in
    --link) link=true ;;
    --no-panel) panel=false ;;
    --panel) place=panel ;;
    --all|-a|-y) all=true ;;
    --list|-l) list_only=true ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    -*) echo "install.sh: unknown option $a (see --help)" >&2; exit 1 ;;
    *) args+=("$a") ;;
  esac
done

for cmd in kpackagetool6 jq; do
  command -v $cmd >/dev/null || { echo "install.sh: $cmd is missing (Plasma 6 and jq are required)" >&2; exit 1; }
done

data_home="${XDG_DATA_HOME:-$HOME/.local/share}"

package_destination() {
  case $1 in
    Plasma/Applet) printf '%s/plasma/plasmoids\n' "$data_home" ;;
    Plasma/Wallpaper) printf '%s/plasma/wallpapers\n' "$data_home" ;;
    *) echo "install.sh: unsupported package type $1" >&2; return 1 ;;
  esac
}

# What's on offer: every folder in plasmoids/, then every folder in wallpapers/, numbered in that order.
# One that needs something this machine doesn't have (Tailscale needs tailscale) is listed but can't be
# picked; one that only makes sense on Omarchy (it needs an omarchy-* command) isn't offered at all where
# Omarchy isn't installed.
all_names=() dirs=()
declare -A dirs_by_name=()
for dir in plasmoids/* wallpapers/*; do
  [[ -d $dir ]] || continue
  name=${dir##*/}
  dirs_by_name["$name"]=${dirs_by_name[$name]:-$dir}
  requires=$(jq -r '."X-JC372-Requires" // empty' "$dir/metadata.json")
  [[ $requires == omarchy-* ]] && ! command -v "$requires" >/dev/null && continue
  all_names+=("$name")
  dirs+=("$dir")
done
title=() desc=() status=() ok=() installed=() default_off=()
for dir in "${dirs[@]}"; do
  m=$dir/metadata.json
  type=$(jq -r .KPackageStructure "$m")
  dest=$(package_destination "$type")
  id=$(jq -r .KPlugin.Id "$m") version=$(jq -r .KPlugin.Version "$m")
  title+=("$(jq -r .KPlugin.Name "$m")")
  desc+=("$(jq -r '.KPlugin.Description // ""' "$m")")
  requires=$(jq -r '."X-JC372-Requires" // empty' "$m")
  [[ $(jq -r '."X-JC372-DefaultOff" // "false"' "$m") == true ]] && default_off+=(1) || default_off+=(0)
  have=$(jq -r '.KPlugin.Version // empty' "$dest/$id/metadata.json" 2>/dev/null || true)
  if [[ -n $requires ]] && ! command -v "$requires" >/dev/null; then
    ok+=(0) installed+=(0); status+=("not available: needs $requires")
  elif [[ -n $have ]]; then
    ok+=(1) installed+=(1)
    [[ $have == "$version" ]] && status+=("installed $have") || status+=("installed $have → $version")
  else
    ok+=(1) installed+=(0); status+=("new · $version")
    ((default_off[${#installed[@]} - 1])) && status[-1]+=" · off by default"  || true
  fi
done

if $list_only; then
  for i in "${!all_names[@]}"; do
    printf '%d. %s (%s) — %s\n   %s\n' $((i + 1)) "${title[i]}" "${all_names[i]}" "${status[i]}" "${desc[i]}"
  done
  exit 0
fi

# A checklist in the terminal: ↑/↓ (or j/k) move, space or a number toggles, a/n all or none,
# enter installs, q quits. Pre-checked: what's already installed, or on a first install everything
# except the widgets that are off by default.
pick() {
  local n=${#all_names[@]} cur=0 drawn=0 key i any=0 cols line l
  for i in "${!installed[@]}"; do ((installed[i])) && any=1; done
  checked=()
  for i in "${!all_names[@]}"; do
    if ((ok[i] && (installed[i] || (!any && !default_off[i])))); then checked+=(1); else checked+=(0); fi
  done
  exec 3>/dev/tty
  cols=$(tput cols 2>/dev/null || echo 80); ((cols > 100)) && cols=100
  local B=$'\e[1m' D=$'\e[2m' R=$'\e[0m' G=$'\e[32m'
  printf '\e[?25l' >&3; trap 'printf "\e[?25h" >&3' EXIT
  while :; do
    local out=("${B}Which widgets should be installed?${R}" "${D}↑/↓ move · space or 1-$n toggle · a all · n none · enter install · q quit${R}" "")
    for i in "${!all_names[@]}"; do
      local mark="[ ]" ptr=" " style=""
      ((ok[i])) || { mark="[-]"; style=$D; }
      ((checked[i])) && mark="[${G}x${R}${style}]"
      ((i == cur)) && { ptr="›"; [[ -z $style ]] && style=$B; }
      out+=("${style}${ptr} ${mark} $((i + 1)). ${title[i]}${R}  ${D}${status[i]}${R}")
      while IFS= read -r l; do out+=("${D}       $l${R}"); done < <(fold -s -w $((cols - 8)) <<<"${desc[i]}")
    done
    out+=("" "${D}Installed widgets you leave unchecked are left as they are.${R}")
    ((drawn)) && printf '\e[%dA' "$drawn" >&3
    printf '\e[J' >&3; printf '%s\n' "${out[@]}" >&3
    drawn=${#out[@]}
    IFS= read -rsn1 key </dev/tty || key=q
    case $key in
      $'\e') read -rsn2 -t 0.05 key </dev/tty || true
             case $key in '[A') cur=$(((cur + n - 1) % n)) ;; '[B') cur=$(((cur + 1) % n)) ;; esac ;;
      k) cur=$(((cur + n - 1) % n)) ;;
      j) cur=$(((cur + 1) % n)) ;;
      ' ') ((ok[cur])) && checked[cur]=$((!checked[cur])) || true ;;
      [1-9]) i=$((key - 1)); ((i < n && ok[i])) && { checked[i]=$((!checked[i])); cur=$i; } || true ;;
      a) for i in "${!all_names[@]}"; do ((ok[i])) && checked[i]=1; done ;;
      n) for i in "${!all_names[@]}"; do checked[i]=0; done ;;
      q) printf '\e[?25h' >&3; echo "Nothing installed."; exit 0 ;;
      '') break ;;
    esac
  done
  printf '\e[?25h' >&3; trap - EXIT
  selected_dirs=()
  for i in "${!dirs[@]}"; do ((checked[i])) && selected_dirs+=("${dirs[i]}") || true; done
  ((${#selected_dirs[@]})) || { echo "Nothing selected, nothing installed."; exit 0; }
}

selected_dirs=()
if ((${#args[@]})); then
  for a in "${args[@]}"; do   # a name, or its number from the list
    if [[ $a =~ ^[0-9]+$ ]] && ((10#$a >= 1 && 10#$a <= ${#dirs[@]})); then
      selected_dirs+=("${dirs[10#$a - 1]}")
    elif [[ -n $a && -n ${dirs_by_name[$a]:-} ]]; then
      selected_dirs+=("${dirs_by_name[$a]}")
    else
      echo "install.sh: no widget named $a" >&2
      exit 1
    fi
  done
elif $all; then
  selected_dirs=("${dirs[@]}")
elif [[ -t 0 && -t 1 ]]; then
  pick
else
  for i in "${!dirs[@]}"; do
    ((installed[i] || !default_off[i])) && selected_dirs+=("${dirs[i]}") || true
  done
fi

ids=() wallpaper_titles=()
for dir in "${selected_dirs[@]}"; do
  id=$(jq -r .KPlugin.Id "$dir/metadata.json")
  # A widget that needs something this machine doesn't have (System update needs Omarchy) is skipped.
  requires=$(jq -r '."X-JC372-Requires" // empty' "$dir/metadata.json")
  if [[ -n $requires ]] && ! command -v "$requires" >/dev/null; then
    if [[ $requires == omarchy-* ]]; then
      echo "skipped    $id ($(jq -r .KPlugin.Name "$dir/metadata.json") is for Omarchy machines)"
    else
      echo "skipped    $id (needs $requires)"
    fi
    continue
  fi
  type=$(jq -r .KPackageStructure "$dir/metadata.json")
  dest=$(package_destination "$type")
  mkdir -p "$dest"
  if $link; then
    if [[ -e $dest/$id && ! -L $dest/$id ]]; then
      echo "$dest/$id is an installed copy; remove it first: kpackagetool6 -t $type -r $id" >&2
      exit 1
    fi
    ln -sfn "$PWD/$dir" "$dest/$id"
    echo "linked     $id -> $PWD/$dir"
  elif [[ -L $dest/$id ]]; then
    echo "$dest/$id is a dev symlink; remove it first to install a copy" >&2
    exit 1
  elif [[ -d $dest/$id ]]; then
    kpackagetool6 -t "$type" -u "$dir" >/dev/null || { echo "failed     $id (kpackagetool6 -u)" >&2; continue; }
    echo "upgraded   $id $(jq -r .KPlugin.Version "$dir/metadata.json")"
  else
    kpackagetool6 -t "$type" -i "$dir" >/dev/null || { echo "failed     $id (kpackagetool6 -i)" >&2; continue; }
    echo "installed  $id $(jq -r .KPlugin.Version "$dir/metadata.json")"
  fi
  case $type in
    Plasma/Applet) ids+=("$id") ;;
    Plasma/Wallpaper) wallpaper_titles+=("$(jq -r .KPlugin.Name "$dir/metadata.json")") ;;
  esac
done

for wallpaper_title in "${wallpaper_titles[@]}"; do
  printf '%s: select it in System Settings → Screen Locking → Appearance.\n' "$wallpaper_title"
done
if ((${#ids[@]} == 0)); then
  ((${#wallpaper_titles[@]})) || echo "Nothing to install."
  exit 0
fi

# A widget that opens its own window (System Monitor's dashboard) belongs to plasmashell, so the
# taskbar would show Plasma's icon for it. Its metadata can name the window and an icon:
#   "X-JC372-WindowTitle": "Shrew — System Monitor", "X-JC372-WindowIcon": "contents/icons/shrew.svg"
# Then the icon is installed as <id>, a hidden desktop entry <id>.desktop uses it, and a KWin rule
# (stored under the widget's id, so re-runs update it) gives plasmashell's window with that exact
# title that desktop entry, and so the icon.
window_rules=false
for id in "${ids[@]}"; do
  dir=$(grep -l "\"$id\"" plasmoids/*/metadata.json | head -1 | xargs dirname)
  title=$(jq -r '."X-JC372-WindowTitle" // empty' "$dir/metadata.json")
  icon=$(jq -r '."X-JC372-WindowIcon" // empty' "$dir/metadata.json")
  [[ -n $title && -n $icon && -f $dir/$icon ]] || continue
  mkdir -p "$data_home/icons/hicolor/scalable/apps" "$data_home/applications"
  cp "$dir/$icon" "$data_home/icons/hicolor/scalable/apps/$id.svg"
  cat > "$data_home/applications/$id.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=$(jq -r .KPlugin.Name "$dir/metadata.json")
Comment=$(jq -r '.KPlugin.Description // ""' "$dir/metadata.json")
Icon=$id
Exec=plasmawindowed $id
NoDisplay=true
DESKTOP
  if command -v kwriteconfig6 >/dev/null && command -v kreadconfig6 >/dev/null; then
    kw() { kwriteconfig6 --file kwinrulesrc --group "$id" --key "$1" "$2"; }
    kw Description "$(jq -r .KPlugin.Name "$dir/metadata.json") window icon (jc372 widgets)"
    kw wmclass org.kde.plasmashell; kw wmclassmatch 1; kw wmclasscomplete false
    kw title "$title"; kw titlematch 1
    kw desktopfile "$id"; kw desktopfilerule 2
    # The rule list is General/Order in current KWin (it migrates the older rules + count to it).
    order=$(kreadconfig6 --file kwinrulesrc --group General --key Order)
    rules=$(kreadconfig6 --file kwinrulesrc --group General --key rules)
    if [[ ,$order,$rules, != *",$id,"* ]]; then
      if [[ -n $order || -z $rules ]]; then
        kwriteconfig6 --file kwinrulesrc --group General --key Order "${order:+$order,}$id"
      else
        rules=$rules,$id
        kwriteconfig6 --file kwinrulesrc --group General --key rules "$rules"
        kwriteconfig6 --file kwinrulesrc --group General --key count "$(tr ',' '\n' <<<"$rules" | grep -c .)"
      fi
    fi
    window_rules=true
    echo "window     $id: \"$title\" shows its own icon"
  fi
done
if $window_rules; then
  command -v kbuildsycoca6 >/dev/null && kbuildsycoca6 >/dev/null 2>&1 || true
  busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null 2>&1 || true
fi

# Start plasmashell detached from this script: kstart where Plasma has it, else setsid.
start_plasmashell() {
  if command -v kstart >/dev/null; then
    kstart plasmashell >/dev/null 2>&1 || (setsid plasmashell >/dev/null 2>&1 &)
  else
    (setsid plasmashell >/dev/null 2>&1 &)
  fi
}

# Restart Plasma once, safely: clear systemd's start-rate counter first (repeated restarts would
# otherwise hit its limit and leave no panel), and wait until a new plasmashell's panels are back.
# Some sessions start plasmashell outside plasma-plasmashell.service. Restarting the unit there only
# starts a second shell that exits at once and leaves the old one running the old widgets, so quit
# that one and start a new one directly.
restart_plasma() {
  echo "reloading Plasma…"
  local old unit_pid n
  old=$(pgrep -xo -u "$(id -u)" plasmashell || true)
  unit_pid=$(systemctl --user show -p MainPID --value plasma-plasmashell.service 2>/dev/null || true)
  systemctl --user reset-failed plasma-plasmashell.service 2>/dev/null || true
  if [[ -n $old && $old == "$unit_pid" ]] && systemctl --user restart plasma-plasmashell.service 2>/dev/null; then
    :
  else
    kquitapp6 plasmashell >/dev/null 2>&1 || { [[ -n $old ]] && kill "$old" 2>/dev/null; } || true
    for _ in $(seq 20); do
      [[ -n $old ]] && kill -0 "$old" 2>/dev/null || break
      sleep 0.5
    done
    start_plasmashell
  fi
  for _ in $(seq 60); do
    # Only a new shell counts: the old one can still answer while it's quitting.
    if [[ $(pgrep -xn -u "$(id -u)" plasmashell || true) != "${old:-none}" ]]; then
      n=$(busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s 'print(panels().length)' 2>/dev/null | grep -oE '[0-9]+' | head -1 || true)
      [[ ${n:-0} -gt 0 ]] && return 0
    fi
    sleep 0.5
  done
  if ! pgrep -x plasmashell >/dev/null; then
    echo "Plasma didn't come back; starting it again…"
    systemctl --user reset-failed plasma-plasmashell.service 2>/dev/null
    systemctl --user start plasma-plasmashell.service 2>/dev/null || start_plasmashell
  fi
}

if ! pgrep -x plasmashell >/dev/null; then
  echo "Plasma isn't running; log in to Plasma and re-run this to place the widgets."
  exit 0
fi
# Placing on a panel needs Plasma to know the new widgets first; the tray only needs its
# settings written, and picks them up on the one restart afterwards.
if ! $panel || [[ $place == panel ]]; then
  restart_plasma
  $panel || exit 0
fi

# Place the widgets: in the system tray (default), or on the first panel with --panel.
list=$(printf '"%s",' "${ids[@]}")
script="var ids = [${list%,}], place = '$place', out = [], p = panels(), trays = [];
for (var i = 0; i < p.length; i++) { var t = p[i].widgets('org.kde.plasma.systemtray'); for (var k = 0; k < t.length; k++) trays.push(t[k]); }
function onPanels(id) { var found = []; for (var j = 0; j < p.length; j++) { var w = p[j].widgets(id); for (var k = 0; k < w.length; k++) found.push(w[k]); } return found; }
if (p.length === 0) { print('no panel'); }
else if (place === 'tray' && trays.length > 0) {
  var tray = trays[0]; tray.currentConfigGroup = ['General'];
  function items(key) { var v = tray.readConfig(key); return v ? String(v).split(',').filter(function(x) { return x !== ''; }) : []; }
  var extra = items('extraItems'), known = items('knownItems');
  for (var i = 0; i < ids.length; i++) {
    var id = ids[i];
    if (extra.indexOf(id) >= 0) out.push('in the tray       ' + id);
    else if (known.indexOf(id) >= 0) out.push('left disabled     ' + id + ' (you disabled it in the tray settings)');
    else { extra.push(id); known.push(id); out.push('added to tray     ' + id); }
    var dup = onPanels(id);
    for (var d = 0; d < dup.length; d++) { dup[d].remove(); out.push('moved off panel   ' + id); }
  }
  tray.writeConfig('extraItems', extra); tray.writeConfig('knownItems', known);
}
else {
  if (place === 'tray') out.push('no system tray found; adding to the panel instead');
  for (var i = 0; i < ids.length; i++) {
    if (onPanels(ids[i]).length > 0) { out.push('already on panel  ' + ids[i]); continue; }
    var added = null;
    try { added = p[0].addWidget(ids[i]); } catch (e) { out.push('could not add ' + ids[i] + ': ' + e); continue; }
    out.push(added ? 'added to panel    ' + ids[i] : 'could not add ' + ids[i] + ' (is the panel layout locked? right-click the desktop → Unlock Widgets)');
  }
}
print(out.join('\\n'));"
if out=$(busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s "$script" 2>&1); then
  sed -E 's/^s "//; s/"$//; s/\\n/\n/g' <<<"$out"
else
  echo "Couldn't place the widgets: $out"
  echo "Enable them by hand: right-click the tray arrow → Configure System Tray → Entries."
  exit 1
fi
if [[ $place == tray ]]; then
  restart_plasma   # loads the new widget versions and the tray's newly enabled entries
  echo "Set each one in the tray: right-click the tray arrow → Configure System Tray → Entries."
fi
