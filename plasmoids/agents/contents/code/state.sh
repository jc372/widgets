#!/bin/bash
# Prints one JSON object for the Agents widget, using Omarchy's own scripts:
#   records  signed-in agents' usage records (omarchy-agent-usage-update writes them)
#   default  the default coding agent (omarchy-default-agent)
#   checks   per provider: first | additional (omarchy-agent-account-add --check)
#   apps     provider -> desktop entry id, for installed desktop apps
source "$(dirname "$0")/env.sh"
dir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/agents/usage"
# jq prints [] and then fails when the glob matches nothing, so only the first line is
# taken; the fallback is for a jq that printed nothing at all.
records=$(jq -cs '[.[] | select(.ready == true)]' "$dir"/*.json 2>/dev/null | head -1)
[[ -n $records ]] || records='[]'
default=$(omarchy-default-agent 2>/dev/null)
checks=$(omarchy-agent-account-add --check 2>/dev/null | jq -Rn '[inputs | split(" ") | {(.[0]): .[1]}] | add // {}')

declare -A app=([agy]=antigravity [claude]=com.anthropic.Claude [codex]=chatgpt [cursor]=cursor
                [grok]=grok-bot [grokbot]=grok-bot [hermes]=hermes-desktop [opencode]=ai.opencode.desktop)
IFS=: read -ra dirs <<<"${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
apps='{}'
shopt -s nullglob
for p in "${!app[@]}"; do
  want=${app[$p],,}
  for d in "${dirs[@]}"; do
    for f in "$d"/applications/*.desktop; do
      id=$(basename "$f" .desktop)
      [[ ${id,,} == "$want" ]] || continue
      apps=$(jq -c --arg p "$p" --arg id "$id" '. + {($p): $id}' <<<"$apps")
      continue 3
    done
  done
done

jq -cn --argjson records "$records" --arg default "$default" --argjson checks "${checks:-{\}}" --argjson apps "$apps" \
  --arg mode "$AGENTS_MODE" --arg assets "$AGENTS_ASSETS" \
  --argjson local "$("$(dirname "$0")/local.sh" list 2>/dev/null || echo '[]')" \
  --argjson detected "$("$(dirname "$0")/local.sh" detect 2>/dev/null || echo '[]')" \
  '{records: $records, default: $default, checks: $checks, apps: $apps, mode: $mode, assets: $assets,
    local: $local, detected: $detected}'
