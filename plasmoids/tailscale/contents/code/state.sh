#!/bin/bash
# Prints the Tailscale widget's state as one JSON object, from the tailscale CLI only (works on
# any distro). `state.sh light` skips the peer list and accounts, for the panel's cheap poll.
#   installed, backend (Running|Stopped|NeedsLogin|...), authUrl, self{name,dns,ip,ipv6,fileSharing},
#   tailnet{name,magicDns}, peers[...] (online first), exitNode (current), accounts[...]
command -v tailscale >/dev/null || { echo '{"installed":false}'; exit 0; }
mode=${1:-full}
args=(--json); [[ $mode == light ]] && args+=(--peers=false)
status=$(timeout 10 tailscale status "${args[@]}" 2>/dev/null)
[[ -n $status ]] || { jq -cn '{installed: true, backend: "NoDaemon"}'; exit 0; }
accounts='[]'
[[ $mode == light ]] || accounts=$(timeout 10 tailscale switch --list --json 2>/dev/null | jq -c 'if type == "array" then . else [] end' 2>/dev/null || echo '[]')
jq -c --argjson accounts "${accounts:-[]}" '
  def short: (. // "") | sub("\\.$"; "");
  def v4: [.[]? | select(test("^[0-9.]+$"))][0] // "";
  def v6: [.[]? | select(test(":"))][0] // "";
  (.Self // {}) as $self |
  {
    installed: true,
    backend: (.BackendState // "Unknown"),
    authUrl: (.AuthURL // ""),
    self: {
      name: ($self.HostName // ""), dns: ($self.DNSName | short),
      ip: ($self.TailscaleIPs | v4), ipv6: ($self.TailscaleIPs | v6), userId: (($self.UserID // "") | tostring),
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
                 lastSeen: (.LastSeen // "")
               }]
            | sort_by([(.online | not), (.name | ascii_downcase)])),
    accounts: [$accounts[] | {id, label: (if (.nickname // "") != "" then .nickname else .account end),
                              tailnet: (.tailnet // ""), selected: (.selected == true)}]
  }
  | .exitNode = ([.peers[] | select(.exitNode)][0].name // "")' <<<"$status"
