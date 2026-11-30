#!/usr/bin/env bash
# Build standard GNOME Shell extension ZIPs. Run without arguments for all five.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."

widgets=("$@")
(("${#widgets[@]}")) || widgets=(agents power tailscale update monitor)
for widget in "${widgets[@]}"; do
    case "$widget" in
        agents|power|tailscale|update|monitor) ;;
        *) printf 'Unknown GNOME widget: %s\n' "$widget" >&2; exit 2 ;;
    esac
done

stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
mkdir -p dist

# Use the development installer on a staged checkout of tracked source files.
# Shared assets and adapter files get the same layout in both install paths.
paths=(LICENSE gnome)
for widget in "${widgets[@]}"; do
    paths+=("plasmoids/$widget/contents")
done
git ls-files -z -- "${paths[@]}" |
    tar --null --files-from=- -cf - |
    tar --extract --file=- --directory="$stage"
XDG_DATA_HOME="$stage/data" bash "$stage/gnome/install.sh" "${widgets[@]}" >&2

for widget in "${widgets[@]}"; do
    uuid="$widget@jc372.github.io"
    extension="$stage/data/gnome-shell/extensions/$uuid"
    archive="$PWD/dist/$uuid.shell-extension.zip"
    install -m 644 "$stage/LICENSE" "$extension/LICENSE"
    # Zip from within the UUID directory to put metadata.json at the archive root.
    # Build a fresh ZIP each time and suppress UID/GID extra attributes.
    (cd -- "$extension" && zip -qrX "$stage/$uuid.zip" .)
    mv -f -- "$stage/$uuid.zip" "$archive"
    printf '%s\n' "$archive"
done
