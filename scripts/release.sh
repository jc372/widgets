#!/bin/bash
# Publish a GitHub release with Plasma packages and GNOME Shell extension ZIPs.
# Widgets keep their own versions; the release tag is the date.
#
#   scripts/release.sh                  a pre-release tagged with today's date (YYYY.MM.DD)
#   scripts/release.sh --final [tag]    a normal release
#   scripts/release.sh --native-dir DIR [tag]  attach both native package sets
#
# Needs gh (logged in) and a clean, pushed main.
set -euo pipefail
cd "$(dirname "$0")/.."

pre=--prerelease tag="" native_dir=""
while (($#)); do
  case $1 in
    --final) pre="" ;;
    --native-dir) native_dir=$(realpath -- "${2:?Missing native package directory}"); shift ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    -*) echo "release.sh: unknown option $1" >&2; exit 2 ;;
    *) tag=$1 ;;
  esac
  shift
done
tag=${tag:-$(date +%Y.%m.%d)}

[[ -z $(git status --porcelain) ]] || { echo "release.sh: commit your changes first" >&2; exit 1; }
git fetch -q
[[ $(git rev-parse HEAD) == $(git rev-parse '@{u}') ]] || { echo "release.sh: push first (HEAD isn't origin's)" >&2; exit 1; }

artifacts=$(scripts/package.sh)
mapfile -t files <<<"$artifacts"
gnome_artifacts=$(scripts/package-gnome.sh)
mapfile -t gnome_files <<<"$gnome_artifacts"
files+=("${gnome_files[@]}")
if [[ -n $native_dir ]]; then
  shopt -s nullglob
  for spec in 'jc372-widgets:all' 'jc372-shrew:shrew'; do
    name=${spec%:*}
    scope=${spec#*:}
    arch=()
    for extension in zst xz gz; do
      candidate="$native_dir/$name-$tag-1-any.pkg.tar.$extension"
      [[ ! -f $candidate ]] || arch+=("$candidate")
    done
    deb="$native_dir/${name}_${tag}-1_all.deb"
    rpm=("$native_dir/$name-$tag-1"*.noarch.rpm)
    if ((${#arch[@]} != 1 || ${#rpm[@]} == 0)) || [[ ! -f $deb ]]; then
      echo "release.sh: missing $tag Arch, Debian, or RPM package for $name in $native_dir" >&2
      exit 1
    fi
    files+=("${arch[@]}" "$deb" "${rpm[@]}")
    source_files=$(scripts/package-native.sh source "$tag" dist "$scope")
    mapfile -t source_assets <<<"$source_files"
    files+=("${source_assets[@]}")
  done
fi
notes=$(mktemp); trap 'rm -f "$notes"' EXIT
{
  echo "## KDE Plasma"
  echo
  echo "Download only the widgets you want. Each \`.plasmoid\` installs on its own:"
  echo "right-click the panel → Add Widgets… → Get New → Install Widget From Local File, or"
  echo "\`kpackagetool6 -t Plasma/Applet -i <file>.plasmoid\`."
  echo
  echo "For the full collection, download \`widgets-installer.tar.gz\`, extract it, and run \`./scripts/install.sh\`"
  echo "from the extracted \`widgets-installer\` directory. The checklist lets you choose which widgets to put in the KDE Plasma system tray."
  echo
  if [[ -n $native_dir ]]; then
    echo "Native packages are available for the full collection (jc372-widgets) and Shrew alone (jc372-shrew)."
    echo "See the repository's native packaging guide for install commands."
    echo
  fi
  echo "| Widget | Version | What it does | Download |"
  echo "|---|---|---|---|"
  for f in "${files[@]}"; do
    [[ $f == *.plasmoid ]] || continue
    name=$(basename "$f" | sed -E 's/-[0-9][^-]*\.plasmoid$//')
    m=plasmoids/$name/metadata.json
    req=$(jq -r '."X-JC372-Requires" // empty' "$m")
    echo "| $(jq -r .KPlugin.Name "$m") | $(jq -r .KPlugin.Version "$m") | $(jq -r .KPlugin.Description "$m")${req:+ (needs \`$req\`)} | \`$(basename "$f")\` |"
  done
  echo
  echo "## GNOME Shell"
  echo
  echo 'Download one `.shell-extension.zip` per widget and run `gnome-extensions install <file>.shell-extension.zip`.'
  echo 'Log out and back in, then enable it in the GNOME Extensions app. Tested on GNOME Shell 51.1.'
  echo
  echo "| Widget | Version | Download |"
  echo "|---|---|---|"
  for f in "${gnome_files[@]}"; do
    archive=$(basename "$f")
    m="gnome/${archive%.shell-extension.zip}/metadata.json"
    echo "| $(jq -r .name "$m") | $(jq -r .version "$m") | \`$archive\` |"
  done
} >"$notes"

gh release create "$tag" "${files[@]}" --title "Widgets $tag" --notes-file "$notes" $pre --target "$(git rev-parse HEAD)"
