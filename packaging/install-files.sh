#!/bin/bash
# Install the common payload into a package build root.
set -euo pipefail
cd "$(dirname "$0")/.."
root=${1:?Pass an absolute package build root}
[[ $root == /* && $root != / ]]

widgets=(plasmoids/*/metadata.json)
if [[ ${2:-all} == shrew ]]; then
    widgets=(plasmoids/monitor/metadata.json)
fi
for widget in "${widgets[@]}"; do
    # Omarchy-only widgets (they need an omarchy-* command, e.g. Omarchy Update) stay out of
    # native packages: a package can't tell whether it lands on Omarchy, and Debian and Fedora
    # never are. Omarchy users get them from the per-user installer, which checks.
    [[ $(jq -r '."X-JC372-Requires" // ""' "$widget") == omarchy-* ]] && continue
    id=$(jq -er '.KPlugin.Id | select(test("^com\\.github\\.jc372\\.[a-z]+$"))' "$widget")
    destination="$root/usr/share/plasma/plasmoids/$id"
    install -d "$destination"
    cp -R "${widget%/metadata.json}/contents" "$widget" "$destination/"
done

# The per-user installer also configures KWin. Native packages ship only the icon
# and desktop entry, so package installs never touch a user's session or settings.
monitor=plasmoids/monitor
id=$(jq -er .KPlugin.Id "$monitor/metadata.json")
icon=$(jq -er '."X-JC372-WindowIcon"' "$monitor/metadata.json")
install -Dm644 "$monitor/$icon" "$root/usr/share/icons/hicolor/scalable/apps/$id.svg"
install -d "$root/usr/share/applications"
cat > "$root/usr/share/applications/$id.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=$(jq -er .KPlugin.Name "$monitor/metadata.json")
Icon=$id
Exec=plasmawindowed $id
NoDisplay=true
DESKTOP
