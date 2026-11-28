#!/bin/bash
# Runs one Tailscale action and prints {ok, error, needsOperator, authUrl}.
#   action.sh up | down | switch <account> | exitnode <ip-or-empty> | operator | send <host> <file>...
# Changing Tailscale needs root or the "operator" permission; when it's missing, needsOperator is
# true and `action.sh operator` grants it to this user (pkexec asks for the password once).
result() { jq -cn --argjson ok "$1" --arg error "${2:-}" --arg url "${3:-}" \
  '{ok: $ok, error: $error, authUrl: $url,
    needsOperator: ($error | test("access denied|Access denied|operator|use .sudo tailscale|permission"; "i"))}'; }
command -v tailscale >/dev/null || { result false "tailscale is not installed"; exit 0; }
run() { out=$("$@" 2>&1); rc=$?; }
case ${1:-} in
  up)
    # `tailscale up` waits for a login when one is needed; the login URL it prints is opened in the
    # browser, and the login carries on in the daemon after this returns.
    run timeout 20 tailscale up
    url=$(grep -oE 'https://login\.tailscale\.com/[^[:space:]]+' <<<"$out" | head -1)
    if [[ -n $url ]]; then xdg-open "$url" >/dev/null 2>&1 & result true "" "$url"; exit 0; fi
    [[ $rc == 0 ]] && result true || result false "$out" ;;
  down) run tailscale down; [[ $rc == 0 ]] && result true || result false "$out" ;;
  switch) run tailscale switch "${2:?account}"; [[ $rc == 0 ]] && result true || result false "$out" ;;
  exitnode) run tailscale set --exit-node="${2:-}"; [[ $rc == 0 ]] && result true || result false "$out" ;;
  operator)
    [[ $USER =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]] || { result false "unexpected user name"; exit 0; }
    run pkexec tailscale set --operator="$USER"; [[ $rc == 0 ]] && result true || result false "$out" ;;
  send)
    host=${2:?host}; shift 2
    (($#)) || { result false "no files"; exit 0; }
    run tailscale file cp "$@" "$host:"; [[ $rc == 0 ]] && result true || result false "$out" ;;
  *) result false "unknown action ${1:-}" ;;
esac
