#!/bin/bash
# Prints one JSON object for the Power widget, from Omarchy's scripts and UPower:
#   battery   omarchy-battery-status --shell (percentage, state, rate, size, time, cycles, threshold)
#   profiles  omarchy-powerprofiles-list --active-state
#   saved     the profile Omarchy remembers for ac and for battery
#   system    omarchy-system-stats (cpu, memory)
#   onBattery UPower's OnBattery
#   rate, charge  UPower history for the last <hours> (default 1): [[unix, value, state], ...] oldest first
hours=${1:-1}
kv() { jq -Rn '[inputs | select(index("\t")) | split("\t") | {(.[0]): (.[1:] | join("\t"))}] | add // {}'; }

battery=$(omarchy-battery-status --shell 2>/dev/null | kv)
profiles=$(omarchy-powerprofiles-list --active-state 2>/dev/null |
  jq -Rn '[inputs | select(length > 0) | split("\t") | {name: .[0], active: (.[1] == "1")}]')
system=$(omarchy-system-stats 2>/dev/null | kv)
on_battery=false
[[ $(busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery 2>/dev/null) == "b true" ]] && on_battery=true

state_dir="${OMARCHY_POWERPROFILES_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/powerprofiles}"
saved_ac=$(cat "$state_dir/ac" 2>/dev/null)
saved_battery=$(cat "$state_dir/battery" 2>/dev/null)

# The laptop battery, the way omarchy-battery-status picks it: a battery_ device
# that is a power supply (a wireless mouse's battery is not).
device=""
while read -r path; do
  if upower -i "$path" 2>/dev/null | grep -qE '^\s*power supply:\s+yes'; then device=$path; break; fi
done < <(upower -e 2>/dev/null | grep '/battery_')

history() {
  [[ -n $device ]] || { echo '[]'; return; }
  busctl --system --json=short call org.freedesktop.UPower "$device" org.freedesktop.UPower.Device \
    GetHistory suu "$1" $((hours * 3600)) 400 2>/dev/null |
    jq -c '[.data[0][] | select(.[1] > 0)] | sort_by(.[0])' 2>/dev/null || echo '[]'
}

jq -cn --argjson battery "$battery" --argjson profiles "${profiles:-[]}" --argjson system "$system" \
  --argjson onBattery "$on_battery" --arg ac "$saved_ac" --arg bat "$saved_battery" \
  --argjson rate "$(history rate)" --argjson charge "$(history charge)" --arg device "$device" \
  '{battery: $battery, profiles: $profiles, saved: {ac: $ac, battery: $bat}, system: $system,
    onBattery: $onBattery, device: $device, rate: $rate, charge: $charge}'
