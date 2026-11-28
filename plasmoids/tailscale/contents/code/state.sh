#!/bin/bash
# Prints the Tailscale widget's state as one JSON object, from the tailscale CLI only (works on
# any distro). `state.sh light` skips the peer list and accounts, for the panel's cheap poll.
#   installed, backend (Running|Stopped|NeedsLogin|...), authUrl, self{name,dns,ip,ipv6,fileSharing},
#   tailnet{name,magicDns}, peers[...] (online first), exitNode (current), accounts[...],
#   version, iface{name,rx,tx} (the tunnel's byte counters), time (for rates; both also in light mode),
#   canControl (this user is root or Tailscale's operator, so up/down/set work without sudo)
command -v tailscale >/dev/null || { echo '{"installed":false}'; exit 0; }
mode=${1:-full}
args=(--json); [[ $mode == light ]] && args+=(--peers=false)
status=$(timeout 10 tailscale status "${args[@]}" 2>/dev/null)
[[ -n $status ]] || { jq -cn '{installed: true, backend: "NoDaemon"}'; exit 0; }
accounts='[]'
# The tunnel interface's byte counters, for live throughput. Absent with userspace networking.
iface='{}'
for dev in tailscale0 utun; do
  if [[ -r /sys/class/net/$dev/statistics/rx_bytes ]]; then
    iface=$(jq -cn --arg name "$dev" --argjson rx "$(cat /sys/class/net/$dev/statistics/rx_bytes)" \
      --argjson tx "$(cat /sys/class/net/$dev/statistics/tx_bytes)" '{name: $name, rx: $rx, tx: $tx}')
    break
  fi
done
[[ $mode == light ]] || accounts=$(timeout 10 tailscale switch --list --json 2>/dev/null | jq -c 'if type == "array" then . else [] end' 2>/dev/null || echo '[]')
operator=$(timeout 5 tailscale debug prefs 2>/dev/null | jq -r '.OperatorUser // ""' 2>/dev/null)
can_control=false
[[ $(id -u) == 0 || ( -n $operator && $operator == "$(id -un)" ) ]] && can_control=true
jq -c --argjson accounts "${accounts:-[]}" --argjson iface "$iface" --argjson time "$(date +%s.%N)" \
  --argjson canControl "$can_control" --arg user "$(id -un)" '
  def short: (. // "") | sub("\\.$"; "");
  def v4: [.[]? | select(test("^[0-9.]+$"))][0] // "";
  def v6: [.[]? | select(test(":"))][0] // "";
  (.Self // {}) as $self |
  {
    installed: true,
    backend: (.BackendState // "Unknown"),
    version: ((.Version // "") | sub("-.*$"; "")),
    canControl: $canControl, user: $user,
    iface: $iface, time: $time,
    authUrl: (.AuthURL // ""),
    self: {
      name: ($self.HostName // ""), dns: ($self.DNSName | short),
      ip: ($self.TailscaleIPs | v4), ipv6: ($self.TailscaleIPs | v6), userId: (($self.UserID // "") | tostring),
      os: ($self.OS // ""), relay: ($self.Relay // ""), keyExpiry: ($self.KeyExpiry // ""),
      fileSharing: ((($self.CapMap // {}) | has("https://tailscale.com/cap/file-sharing"))
                    or ((($self.Capabilities // []) | index("https://tailscale.com/cap/file-sharing")) != null))
    },
    tailnet: { name: (.CurrentTailnet.Name // ""), magicDns: (.CurrentTailnet.MagicDNSSuffix // "") },
    peers: ([(.Peer // {}) | to_entries[] | .value
             | select((.HostName // "") != "" and ((.Tags // []) | index("tag:mullvad-exit-node")) == null)
             | {
                 id: (.ID // .PublicKey // .HostName), name: .HostName, dns: (.DNSName | short), os: (.OS // ""),
                 ip: (.TailscaleIPs | v4), ipv6: (.TailscaleIPs | v6), online: (.Online == true),
                 exitNode: (.ExitNode == true), exitNodeOption: (.ExitNodeOption == true),
                 taildrop: (if (.TaildropTarget | type) == "number" and .TaildropTarget != 0 then .TaildropTarget == 1
                            else ((.UserID // "") | tostring) == (($self.UserID // "") | tostring) end),
                 lastSeen: (.LastSeen // ""),
                 # Connection: direct (an endpoint address), a peer relay, or a DERP relay server.
                 active: (.Active == true), direct: ((.CurAddr // "") != ""), peerRelay: ((.PeerRelay // "") != ""),
                 relay: (.Relay // ""), rx: (.RxBytes // 0), tx: (.TxBytes // 0),
                 lastHandshake: (if (.LastHandshake // "") | startswith("0001-") then "" else (.LastHandshake // "") end),
                 keyExpiry: (.KeyExpiry // "")
               }]
            | sort_by([(.online | not), (.name | ascii_downcase)])),
    accounts: [$accounts[] | {id, label: (if (.nickname // "") != "" then .nickname else .account end),
                              tailnet: (.tailnet // ""), selected: (.selected == true)}]
  }
  | .exitNode = ([.peers[] | select(.exitNode)][0].name // "")' <<<"$status"
