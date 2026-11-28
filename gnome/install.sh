#!/bin/bash
# Install the GNOME indicators for the jc372 widgets.
#
# The GNOME front-end does not reimplement any measurement: it runs the Plasma widgets'
# own collector scripts, copied into the extension's bin/ directory. plasmoids/ is only
# read here, never modified, so installing this cannot change the KDE widgets.
#
#   gnome/install.sh              install (and enable)
#   gnome/install.sh --no-enable  install only
#   gnome/install.sh --uninstall  remove the extension
set -euo pipefail
cd "$(dirname "$0")/.."

uuid=jc372-widgets@jc372.github.io
target="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions/$uuid"

if [[ ${1:-} == --uninstall ]]; then
    gnome-extensions disable "$uuid" 2>/dev/null || true
    rm -rf "$target"
    echo "removed $target"
    exit 0
fi

command -v python3 >/dev/null || { echo "python3 is required (Shrew's sampler)" >&2; exit 1; }

rm -rf "$target"
mkdir -p "$target/bin" "$target/icons"
cp -a gnome/extension/. "$target/"

shopt -s nullglob
copy_collectors() { # plasmoid dir, name under bin/
    # The collectors keep their own layout: several of them reach into ../vendor (the
    # bundled Omarchy helpers), so code/ and vendor/ are copied side by side, exactly as
    # they sit inside the plasmoid.
    local contents="plasmoids/$1/contents" name=$2
    if [[ ! -d $contents/code ]]; then
        echo "no collectors in $contents/code" >&2
        exit 1
    fi
    mkdir -p "$target/bin/$name"
    cp -a "$contents/code" "$target/bin/$name/code"
    [[ -d $contents/vendor ]] && cp -a "$contents/vendor" "$target/bin/$name/vendor"
    chmod +x "$target/bin/$name"/code/*.sh
    echo "collectors  $name <- $contents/code"
}
copy_collectors monitor monitor
copy_collectors tailscale tailscale
copy_collectors power power
copy_collectors agents agents

cp plasmoids/monitor/contents/icons/shrew.svg "$target/icons/shrew.svg"
echo "installed   $target"

if [[ ${1:-} == --no-enable ]]; then
    echo "enable with: gnome-extensions enable $uuid"
    exit 0
fi

if command -v gnome-extensions >/dev/null; then
    gnome-extensions enable "$uuid" 2>/dev/null && echo "enabled     $uuid" \
        || echo "enable it from Extensions (or log out and back in), then: gnome-extensions enable $uuid"
else
    echo "gnome-extensions not found; enable it from the Extensions app"
fi
