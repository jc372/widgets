#!/bin/bash
# Tests for scripts/install.sh, run in a throwaway HOME with a fake kpackagetool6 and no running Plasma.
#   tests/installer/test_install.sh        (from the repo root)
set -uo pipefail
cd "$(dirname "$0")/../.."
repo=$PWD
fails=0
pass() { echo "ok   $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }

setup() {
  sandbox=$(mktemp -d)
  export HOME=$sandbox/home XDG_DATA_HOME=$sandbox/home/.local/share
  mkdir -p "$HOME" "$sandbox/bin"
  log=$sandbox/kpackagetool6.log
  # Fake kpackagetool6: logs its arguments and installs by copying, like the real one.
  cat > "$sandbox/bin/kpackagetool6" <<STUB
#!/bin/bash
echo "\$*" >> "$log"
type=\$2 dir=\$4
case \$type in Plasma/Applet) sub=plasmoids ;; Plasma/Wallpaper) sub=wallpapers ;; *) exit 2 ;; esac
id=\$(jq -r .KPlugin.Id "\$dir/metadata.json")
mkdir -p "$XDG_DATA_HOME/plasma/\$sub/\$id" && cp "\$dir/metadata.json" "$XDG_DATA_HOME/plasma/\$sub/\$id/"
STUB
  # No Plasma running: the installer stops before touching the tray, panel or plasmashell.
  printf '#!/bin/bash\nexit 1\n' > "$sandbox/bin/pgrep"
  chmod +x "$sandbox/bin/"*
  export PATH=$sandbox/bin:/usr/bin:/bin
  : > "$log"
}
run() { (cd "$repo" && scripts/install.sh "$@" </dev/null 2>&1); }

# 1. The list offers Pixel Voyage after the plasmoids, marked off by default.
setup
out=$(run --list)
last=$(grep -E '^[0-9]+\. ' <<<"$out" | tail -1)
[[ $last == *"Pixel Voyage (pixel-voyage)"* && $last == *"off by default"* ]] && pass "list offers Pixel Voyage last, off by default" \
  || fail "list: last entry is '$last'"
grep -q "Quick Wheel (wheel).*off by default" <<<"$out" && pass "Quick Wheel is offered and off by default" || fail "Quick Wheel not off by default"

# 2. The default (non-interactive) install leaves default-off entries alone.
setup
out=$(run)
grep -q "pixel-voyage" "$log" && fail "default install installed Pixel Voyage" || pass "default install skips Pixel Voyage"
grep -q "plasmoids/wheel" "$log" && fail "default install installed Quick Wheel" || pass "default install skips Quick Wheel"
grep -q "plasmoids/agents" "$log" && pass "default install still installs the default widgets" || fail "default install skipped agents: $out"

# 3. Naming it installs it as a wallpaper, and never as an applet.
setup
out=$(run pixel-voyage)
grep -qx -- "-t Plasma/Wallpaper -i wallpapers/pixel-voyage" "$log" && pass "named install uses Plasma/Wallpaper" \
  || fail "named install: $(cat "$log") / $out"
[[ -f $XDG_DATA_HOME/plasma/wallpapers/com.github.jc372.pixel-voyage/metadata.json ]] && pass "installed under plasma/wallpapers" \
  || fail "not installed under plasma/wallpapers"
grep -q "Applet.*pixel-voyage" "$log" && fail "installed the wallpaper as an applet" || pass "no applet install for the wallpaper"
grep -qi "screen locking" <<<"$out" && pass "tells the user where to select it" || fail "no Screen Locking hint: $out"

# 4. Installing it again upgrades it.
out=$(run pixel-voyage)
grep -qx -- "-t Plasma/Wallpaper -u wallpapers/pixel-voyage" "$log" && pass "second install upgrades" || fail "no upgrade: $(cat "$log")"

# 5. The number from the list works too.
setup
n=$(run --list | grep -E '^[0-9]+\. Pixel Voyage' | cut -d. -f1)
run "$n" >/dev/null
grep -q "Plasma/Wallpaper -i wallpapers/pixel-voyage" "$log" && pass "installs by list number ($n)" || fail "number $n did not install it"

# 6. --all includes it.
setup
run --all >/dev/null
grep -q "Plasma/Wallpaper -i wallpapers/pixel-voyage" "$log" && pass "--all includes Pixel Voyage" || fail "--all skipped it"

# 7. --link symlinks it into plasma/wallpapers.
setup
run --link pixel-voyage >/dev/null
target=$(readlink "$XDG_DATA_HOME/plasma/wallpapers/com.github.jc372.pixel-voyage" || true)
[[ $target == "$repo/wallpapers/pixel-voyage" ]] && pass "--link symlinks the wallpaper" || fail "--link: '$target'"

# 8. Unknown names still fail.
setup
run no-such-widget >/dev/null && fail "unknown name accepted" || pass "unknown name rejected"

# 9. The installer bundle ships the wallpaper.
out=$(cd "$repo" && scripts/package.sh 2>&1)
bundle=$(ls -t "$repo"/dist/widgets-installer*.tar.gz 2>/dev/null | head -1)
[[ -n $bundle ]] && tar -tzf "$bundle" | grep -q "widgets-installer/wallpapers/pixel-voyage/metadata.json" \
  && pass "installer bundle includes wallpapers/pixel-voyage" || fail "bundle lacks the wallpaper: $out"

echo "$fails failed"
exit $((fails > 0))
