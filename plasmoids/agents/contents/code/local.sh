#!/bin/bash
# Local model servers: OpenAI-compatible endpoints you already run (llama.cpp's
# llama-server, Ollama, LM Studio, vLLM, ...). The widget only points at them; it
# never installs or starts a model.
#
#   local.sh list                    saved servers, each checked: [{id,name,url,model,online,models}]
#   local.sh detect                  servers answering on the usual local ports, not saved yet
#   local.sh probe <url>             {url, online, models} (url normalised to the base that answered)
#   local.sh add <name> <url> <model>
#   local.sh remove <id>
#   local.sh open <id>               opencode in a terminal, on that server's model
#
# Saved in ${XDG_CONFIG_HOME:-~/.config}/com.github.jc372.agents/local-models.json, outside the
# widget, so it survives reinstalls. Opening passes the server to opencode as a launch-time
# provider (OPENCODE_CONFIG_CONTENT) named "local", so opencode's own config is never edited
# and Omarchy's local usage collector counts the tokens.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
file="${XDG_CONFIG_HOME:-$HOME/.config}/com.github.jc372.agents/local-models.json"
saved() { [[ -r $file ]] && jq -c 'if type == "array" then . else [] end' "$file" 2>/dev/null || echo '[]'; }

# models <base>: the model ids a base URL serves, or nothing if it doesn't answer.
models() { curl -fsS -m "${TIMEOUT:-1.5}" -H 'Authorization: Bearer local' "${1%/}/models" 2>/dev/null | jq -c '[.data[]?.id] | select(length > 0)' 2>/dev/null; }

# probe <url>: try the URL as given, then with /v1 added.
probe() {
  local url=${1%/} m
  [[ $url == *://* ]] || url="http://$url"
  for base in "$url" "$url/v1"; do
    if m=$(models "$base") && [[ -n $m ]]; then
      jq -cn --arg url "$base" --argjson models "$m" '{url: $url, online: true, models: $models}'
      return
    fi
  done
  jq -cn --arg url "$url" '{url: $url, online: false, models: []}'
}

case ${1:-list} in
  list)
    out='[]'
    while IFS= read -r s; do
      [[ -n $s ]] || continue
      m=$(models "$(jq -r .url <<<"$s")")
      out=$(jq -c --argjson s "$s" --argjson m "${m:-[]}" '. + [$s + {online: ($m | length > 0), models: $m}]' <<<"$out")
    done < <(saved | jq -c '.[]')
    echo "$out" ;;
  detect)
    known=$(saved)
    out='[]'
    for spec in "llama.cpp|http://127.0.0.1:8080/v1" "Ollama|http://127.0.0.1:11434/v1" \
                "LM Studio|http://127.0.0.1:1234/v1" "vLLM|http://127.0.0.1:8000/v1"; do
      name=${spec%%|*} url=${spec#*|}
      jq -e --arg u "$url" 'any(.[]; .url == $u or .url == ($u | sub("127.0.0.1"; "localhost")))' <<<"$known" >/dev/null && continue
      TIMEOUT=0.7 m=$(TIMEOUT=0.7 models "$url") || continue
      [[ -n $m ]] && out=$(jq -c --arg n "$name" --arg u "$url" --argjson m "$m" '. + [{name: $n, url: $u, models: $m}]' <<<"$out")
    done
    echo "$out" ;;
  probe)
    probe "${2:?Usage: local.sh probe <url>}" ;;
  add)
    name=${2:?Usage: local.sh add <name> <url> <model>} url=${3:?} model=${4:?}
    id=$(tr -cs 'a-z0-9' '-' <<<"${name,,}-${model,,}" | sed 's/^-*//; s/-*$//' | cut -c1-48)
    mkdir -p "$(dirname "$file")"
    saved | jq --arg id "$id" --arg n "$name" --arg u "${url%/}" --arg m "$model" \
      '[.[] | select(.id != $id)] + [{id: $id, name: $n, url: $u, model: $m}]' >"$file.tmp" && mv "$file.tmp" "$file"
    echo "$id" ;;
  remove)
    id=${2:?Usage: local.sh remove <id>}
    saved | jq --arg id "$id" '[.[] | select(.id != $id)]' >"$file.tmp" && mv "$file.tmp" "$file" ;;
  open)
    id=${2:?Usage: local.sh open <id>}
    s=$(saved | jq -c --arg id "$id" '.[] | select(.id == $id)')
    [[ -n $s ]] || { notify-send -a Agents "Local model not found" "$id"; exit 1; }
    if ! command -v opencode >/dev/null; then
      notify-send -a Agents "opencode is not installed" "Local models open in opencode. Install it, then try again."
      exit 1
    fi
    config=$(jq -c '{
      "$schema": "https://opencode.ai/config.json",
      provider: {local: {npm: "@ai-sdk/openai-compatible", name: .name,
                         options: {baseURL: .url, apiKey: "local"}, models: {(.model): {name: .model}}}},
      model: ("local/" + .model)}' <<<"$s")
    # opencode 2 runs sessions in a shared background service that wouldn't see this
    # config; --standalone gives the session its own server.
    args=(opencode)
    opencode --help 2>&1 | grep -q -- '--standalone' && args+=(--standalone)
    source "$here/env.sh"   # the terminal stand-in when there's no Omarchy
    if command -v omarchy-launch-tui >/dev/null; then
      exec env OPENCODE_CONFIG_CONTENT="$config" omarchy-launch-tui --app-id=org.omarchy.opencode "${args[@]}"
    fi
    exec env OPENCODE_CONFIG_CONTENT="$config" "$here/../vendor/kde-bin/terminal-run" "${args[@]}" ;;
  *)
    sed -n '2,20p' "$0" >&2; exit 1 ;;
esac
