#!/usr/bin/env bash
set -euo pipefail

here=$(cd -- "$(dirname -- "$0")" && pwd)
uuid=agents@jc372.github.io
target="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions/$uuid"
backend="$here/../plasmoids/agents/contents"

install -d "$target/backend"
install -m 644 "$here/$uuid/"{metadata.json,extension.js} "$target/"
cat "$here/panel.css" "$here/$uuid/stylesheet.css" > "$target/stylesheet.css"
cp -a -- "$backend/"{code,images,vendor} "$target/backend/"
sed 's/#232629/#000000/g' "$backend/images/robot.svg" > "$target/backend/images/robot-symbolic.svg"
terminal="$target/backend/vendor/kde-bin/terminal-run"
mv -- "$terminal" "$terminal-fallback"
install -m 755 "$here/terminal-run" "$terminal"
printf 'Installed %s\n' "$target"
