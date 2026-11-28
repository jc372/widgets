#!/bin/bash
# Collect what's needed to debug the widgets on this machine, to paste into an issue. The whole
# report is masked: your home directory, user name, host name, email addresses and IP addresses
# are replaced, and no usage records or tokens are printed. Read it over before posting anyway.
#
#   scripts/doctor.sh                 print the report
#   scripts/doctor.sh > doctor.txt    save it to attach
cd "$(dirname "$0")/.."
# Literal replacements (home, user, host) go through awk so no character in them needs escaping.
mask() {
  awk -v home="$HOME" -v user="$(id -un)" -v host="$(hostname 2>/dev/null || cat /etc/hostname 2>/dev/null)" '
    function swap(s, from, to,   i, out) {
      if (from == "") return s
      out = ""
      while ((i = index(s, from)) > 0) { out = out substr(s, 1, i - 1) to; s = substr(s, i + length(from)) }
      return out s
    }
    { print swap(swap($0, home, "~"), host, "<host>") }' |
  # The user name only as a whole word, so short names don't mangle e.g. "jc372" in widget ids.
  sed -E "s/\\b$(id -un | sed 's/[^A-Za-z0-9_]/\\&/g')\\b/<user>/g" |
  sed -E 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<email>/g
          s/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/<ip>/g
          s/\b([0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4}\b/<ip6>/g'
}
section() { printf '\n## %s\n' "$1"; }
plasmoids="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids"

{
echo "# Widgets (KDE Plasma) doctor — $(date -Iseconds)"
section "System"
. /etc/os-release 2>/dev/null; echo "distro: ${PRETTY_NAME:-?}"
echo "arch: $(uname -m), kernel $(uname -r)"
echo "plasma: $(plasmashell --version 2>&1 | head -1)"
echo "session: ${XDG_CURRENT_DESKTOP:-?} / ${XDG_SESSION_TYPE:-?}"
echo "repo: $(git rev-parse --short HEAD 2>/dev/null) $(git status -s 2>/dev/null | wc -l | tr -d ' ') local changes"
echo "omarchy: $(command -v omarchy-agent-usage-update >/dev/null && echo installed || echo 'not installed (KDE mode)')"

section "Tools"
for c in kpackagetool6 plasmashell jq python3 curl notify-send gtk-launch upower powerprofilesctl busctl opencode xdg-terminal-exec konsole; do
  p=$(command -v $c 2>/dev/null) && echo "ok      $c ($p)" || echo "MISSING $c"
done
echo "python3: $(python3 --version 2>&1)"
run="$plasmoids/com.github.jc372.agents/contents/code/run.sh"
if [[ -f $run ]]; then
  echo "agents mode: $(bash "$run" 'echo $AGENTS_MODE' 2>&1)"
  echo "mise for sign-ins: $(bash "$run" 'command -v mise' 2>&1) -> real: $(bash "$run" 'for d in ${PATH//:/ }; do [[ -x $d/mise && $(readlink -f $d/mise) != $(readlink -f "$(command -v mise)") ]] && { $d/mise --version; break; }; done; [[ -x ~/.local/bin/mise ]] && ~/.local/bin/mise --version' 2>&1 | head -1)"
  grep -q 'MISE_MINIMUM_RELEASE_AGE}d' "$plasmoids/com.github.jc372.agents/contents/vendor/kde-bin/mise" 2>/dev/null \
    && echo "mise release-age fix: installed" || echo "mise release-age fix: NOT installed (git pull && scripts/install.sh)"
fi
fc-list ':charset=f16a3' family 2>/dev/null | head -1 | sed 's/^/nerd font: /' | grep . || echo "nerd font: none (fallback icons)"

section "Installed widgets"
kpackagetool6 -t Plasma/Applet -l 2>/dev/null | grep -E 'jc372' || echo "none found by kpackagetool6"
ls -lgo "$plasmoids" 2>&1 | grep -E 'jc372|total' || echo "no $plasmoids"
for d in "$plasmoids"/com.github.jc372.*; do
  [[ -e $d ]] || continue
  echo "$(basename "$d"): version $(jq -r .KPlugin.Version "$d/metadata.json" 2>/dev/null), $(find -L "$d" -type f | wc -l) files, non-executable scripts: $(find -L "$d/contents" -path '*bin/*' -type f ! -perm -u+x 2>/dev/null | wc -l)"
done

section "Panels"
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s '
var p = panels(), out = ["panels: " + p.length];
for (var i = 0; i < p.length; i++) { var w = p[i].widgets(), t = [];
  for (var k = 0; k < w.length; k++) t.push(w[k].type);
  out.push("panel " + i + " (" + p[i].location + ", screen " + p[i].screen + "): " + t.join(", ")); }
var d = desktops(), n = 0;
for (var j = 0; j < d.length; j++) { var dw = d[j].widgets(); for (var m = 0; m < dw.length; m++) if (String(dw[m].type).indexOf("jc372") >= 0) n++; }
out.push("on the desktop: " + n);
print(out.join("\n"));' 2>&1 | sed -E 's/^s "//; s/"$//; s/\\n/\n/g'

section "Widget scripts"
for w in agents power; do
  d="$plasmoids/com.github.jc372.$w/contents/code"
  [[ -x $d/state.sh || -f $d/state.sh ]] || { echo "$w: state.sh not installed"; continue; }
  out=$(timeout 30 bash "$d/state.sh" 1 2>&1); rc=$?
  if jq -e . >/dev/null 2>&1 <<<"$out"; then
    case $w in
      agents) jq -c '{mode, agents: [.records[].id], default, local: [.local[]? | {name, online}], detected: [.detected[]?.name]}' <<<"$out" ;;
      power) jq -c '{battery: .battery, profiles: [.profiles[]? | .name + (if .active then "*" else "" end)], onBattery, history: (.rate | length)}' <<<"$out" ;;
    esac | sed "s/^/$w: /"
  else
    echo "$w: state.sh exit $rc:"; head -20 <<<"$out"
  fi
done

section "Plasma log (this boot, widget lines)"
journalctl --user -b --no-pager -o short-iso 2>/dev/null |
  grep -E 'jc372|plasmoids/|agents:|power:|Could not find plugin|Failed to load|kpackage' | tail -60
echo "(end)"
} 2>&1 | mask
