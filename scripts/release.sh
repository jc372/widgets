#!/bin/bash
# Publish a GitHub release with one .plasmoid download per widget, and notes that say what each
# one does and how to install it. Widgets keep their own versions; the release tag is the date.
#
#   scripts/release.sh                  a pre-release tagged with today's date (YYYY.MM.DD)
#   scripts/release.sh --final [tag]    a normal release
#
# Needs gh (logged in) and a clean, pushed main.
set -euo pipefail
cd "$(dirname "$0")/.."

pre=--prerelease tag=""
for a in "$@"; do
  case $a in
    --final) pre="" ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) tag=$a ;;
  esac
done
tag=${tag:-$(date +%Y.%m.%d)}

[[ -z $(git status --porcelain) ]] || { echo "release.sh: commit your changes first" >&2; exit 1; }
git fetch -q
[[ $(git rev-parse HEAD) == $(git rev-parse '@{u}') ]] || { echo "release.sh: push first (HEAD isn't origin's)" >&2; exit 1; }

rm -rf dist
mapfile -t files < <(scripts/package.sh)
notes=$(mktemp); trap 'rm -f "$notes"' EXIT
{
  echo "Download only the widgets you want. Each \`.plasmoid\` installs on its own:"
  echo "right-click the panel → Add Widgets… → Get New → Install Widget From Local File, or"
  echo "\`kpackagetool6 -t Plasma/Applet -i <file>.plasmoid\`."
  echo
  echo "Or clone the repo and run \`scripts/install.sh\`, which lets you tick the ones you want and puts them in the"
  echo "system tray."
  echo
  echo "| Widget | Version | What it does | Download |"
  echo "|---|---|---|---|"
  for f in "${files[@]}"; do
    name=$(basename "$f" | sed -E 's/-[0-9][^-]*\.plasmoid$//')
    m=plasmoids/$name/metadata.json
    req=$(jq -r '."X-JC372-Requires" // empty' "$m")
    echo "| $(jq -r .KPlugin.Name "$m") | $(jq -r .KPlugin.Version "$m") | $(jq -r .KPlugin.Description "$m")${req:+ (needs \`$req\`)} | \`$(basename "$f")\` |"
  done
} >"$notes"

gh release create "$tag" "${files[@]}" --title "Widgets $tag" --notes-file "$notes" $pre --target "$(git rev-parse HEAD)"
