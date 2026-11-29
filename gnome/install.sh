#!/usr/bin/env bash
set -euo pipefail

here=$(cd -- "$(dirname -- "$0")" && pwd)
target="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions"
(($#)) || set -- agents power tailscale update monitor
for widget in "$@"; do
    case "$widget" in
        agents) "$here/install-agents.sh"; continue ;;
        power|tailscale|update|monitor) ;;
        *) printf 'Unknown GNOME widget: %s\n' "$widget" >&2; exit 2 ;;
    esac
    uuid="$widget@jc372.github.io"
    destination="$target/$uuid"
    backend="$here/../plasmoids/$widget/contents"
    install -d "$destination/backend"
    install -m 644 "$here/$uuid/"{metadata.json,extension.js} "$here/panel.js" "$destination/"
    install -m 644 "$here/panel.css" "$destination/stylesheet.css"
    cp -a -- "$backend/code" "$destination/backend/"
    if [[ $widget == monitor ]]; then
        install -d "$destination/backend/"{ui,icons}
        install -m 644 "$backend/ui/"{MonitorWindow,Bars,ColumnBars,DiskMap,ShrewIcon,Trend}.qml \
            "$backend/ui/Treemap.js" "$destination/backend/ui/"
        install -m 644 "$backend/icons/shrew.svg" "$destination/backend/icons/"
        install -m 644 "$here/$uuid/dashboard.py" "$destination/"
    fi
    printf 'Installed %s\n' "$destination"
done
