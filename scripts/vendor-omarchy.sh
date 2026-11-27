#!/bin/bash
# Copy Omarchy's agent usage/account scripts into the Agents widget, so it works on
# Plasma machines without Omarchy (CachyOS, Bazzite, ...). Omarchy is MIT licensed:
# its LICENSE travels with the files, and NOTICE records where they came from.
#
#   scripts/vendor-omarchy.sh [commit]    default: the commit in plasmoids/agents/contents/vendor/omarchy/COMMIT
#
# Never edit the files under vendor/omarchy by hand: re-run this to update them.
# KDE replacements for Omarchy desktop helpers live in vendor/kde-bin (ours).
set -euo pipefail
cd "$(dirname "$0")/.."

dest=plasmoids/agents/contents/vendor/omarchy
commit=${1:-$(cat "$dest/COMMIT" 2>/dev/null || echo 65d3982b3c435351d7d013674165c7c14b530226)}
repo=https://github.com/omacom/omarchy

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git clone -q --filter=blob:none --no-checkout "$repo" "$tmp/omarchy"
git -C "$tmp/omarchy" checkout -q "$commit"
commit=$(git -C "$tmp/omarchy" rev-parse HEAD)
src=$tmp/omarchy

# What the Agents widget needs: the usage collectors and their shared library, the
# account scripts, the agent marks, and the English strings the scripts print.
files=(
  LICENSE
  bin/omarchy-agent-account-add bin/omarchy-agent-account-home bin/omarchy-agent-account-list
  bin/omarchy-agent-account-remove bin/omarchy-agent-account-rename bin/omarchy-agent-account-state
  bin/omarchy-agent-account-threshold bin/omarchy-agent-account-use
  bin/omarchy-agent-logo bin/omarchy-i18n
  shell/plugins/agents/collectors.py
  default/i18n/en/cli.json default/i18n/plural.jq default/i18n/locales.json
)
mapfile -t collectors < <(cd "$src" && ls bin/omarchy-agent-usage-*)
mapfile -t assets < <(cd "$src" && ls shell/plugins/agents/assets/*.svg)

rm -rf "$dest"
for f in "${files[@]}" "${collectors[@]}" "${assets[@]}"; do
  install -D -m "$([[ $f == bin/* ]] && echo 755 || echo 644)" "$src/$f" "$dest/$f"
done
echo "$commit" >"$dest/COMMIT"
cat >"$dest/NOTICE" <<EOF
These files are copied unmodified from Omarchy ($repo),
commit $commit, by scripts/vendor-omarchy.sh.

Omarchy is Copyright (c) David Heinemeier Hansson and its contributors, and is
released under the MIT License; see LICENSE in this directory. Thank you to the
Omarchy project for the agent usage collectors and account scripts used here.
EOF
echo "vendored ${#files[@]} files, ${#collectors[@]} collectors, ${#assets[@]} marks from $commit"
du -sh "$dest"
