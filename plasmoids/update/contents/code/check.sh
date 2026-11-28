#!/bin/bash
# Prints {omarchy, available, lines, checkedAt} using Omarchy's own check
# (omarchy-update-available: exit 0 and one line per update when there are any).
if ! command -v omarchy-update-available >/dev/null; then
  jq -cn '{omarchy: false, available: false, lines: [], checkedAt: now}'
  exit 0
fi
out=$(timeout 120 omarchy-update-available 2>/dev/null); rc=$?
jq -cn --argjson available "$([[ $rc == 0 ]] && echo true || echo false)" --arg out "$out" \
  '{omarchy: true, available: $available, lines: (if $available then ($out | split("\n") | map(select(length > 0))) else [] end), checkedAt: now}'
