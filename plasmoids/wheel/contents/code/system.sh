#!/usr/bin/env bash
# One request per invocation. State queries stay read-only and return JSON.
set -euo pipefail
export LC_ALL=C

audio_level() {
    local output
    output=$(wpctl get-volume "$1") || return
    [[ $output =~ ^Volume:[[:space:]]+([0-9.]+) ]] || return 1
    jq -cn --argjson level "${BASH_REMATCH[1]}" --arg info "$output" '
        {level:$level, muted:($info | contains("[MUTED]"))}'
}

wifi_state() {
    local radio network profiles
    radio=$(nmcli radio wifi)
    network=""
    if [[ $radio == enabled ]]; then
        network=$(nmcli -t --escape no -f IN-USE,SSID device wifi list --rescan no |
            sed -n 's/^\*://p' | head -n 1) || network=""
    fi
    profiles=$(nmcli -t --escape no -f UUID,TYPE,NAME connection show)
    jq -cn --arg radio "$radio" --arg network "$network" --arg profiles "$profiles" '
        {powered:($radio == "enabled"), network:$network,
         profiles:($profiles | split("\n") |
           map(capture("^(?<id>[^:]+):(?:802-11-wireless|wifi):(?<name>.*)$")))}'
}

bluetooth_state() {
    local controller paired connected
    controller=$(bluetoothctl --timeout 5 show)
    if [[ $controller != *Powered:* ]]; then
        echo 'No Bluetooth adapter found.' >&2
        return 1
    fi
    paired=$(bluetoothctl --timeout 5 devices Paired)
    connected=$(bluetoothctl --timeout 5 devices Connected)
    jq -cn --arg controller "$controller" --arg paired "$paired" --arg connected "$connected" '
        def devices: split("\n") | map(capture("^Device (?<id>[A-Fa-f0-9:]+) (?<name>.*)$"));
        ($connected | devices | map(.id)) as $online |
        {powered:($controller | test("Powered:\\s+yes")),
         devices:($paired | devices | map(. + {connected:(.id as $id | $online | index($id) != null)}))}'
}

bluetooth_action() {
    local result
    if ! result=$(bluetoothctl "$@" 2>&1) || [[ $result =~ Failed|failure|not[[:space:]]available|No[[:space:]]default[[:space:]]controller ]]; then
        printf '%s\n' "${result:-Bluetooth did not accept the change.}" >&2
        return 1
    fi
}

case ${1:-} in
    audio)
        output=$(audio_level @DEFAULT_AUDIO_SINK@ || echo null)
        input=$(audio_level @DEFAULT_AUDIO_SOURCE@ || echo null)
        jq -cn --argjson output "$output" --argjson input "$input" '{output:$output,input:$input}'
        ;;
    volume)
        [[ ${2:-} =~ ^(100|[1-9]?[0-9])$ ]] || exit 2
        wpctl set-volume @DEFAULT_AUDIO_SINK@ "$2%"
        ;;
    speaker-mute) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
    mic-mute) wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle ;;
    wifi) wifi_state ;;
    wifi-power)
        [[ ${2:-} == on || ${2:-} == off ]] || exit 2
        nmcli radio wifi "$2"
        ;;
    wifi-connect)
        [[ ${2:-} =~ ^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$ ]] || exit 2
        nmcli --wait 25 connection up uuid "$2"
        ;;
    bluetooth) bluetooth_state ;;
    bt-power)
        [[ ${2:-} == on || ${2:-} == off ]] || exit 2
        bluetooth_action --timeout 8 power "$2"
        ;;
    bt-device)
        [[ ${2:-} == connect || ${2:-} == disconnect ]] || exit 2
        [[ ${3:-} =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]] || exit 2
        bluetooth_action --timeout 20 "$2" "$3"
        ;;
    *) echo 'Unknown system control.' >&2; exit 2 ;;
esac
