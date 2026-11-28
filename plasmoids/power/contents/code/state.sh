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


on_battery=false
[[ $(busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery 2>/dev/null) == "b true" ]] && on_battery=true

source "$(dirname "$0")/paths.sh"
saved_ac=$(cat "$POWER_STATE_DIR/ac" 2>/dev/null)
saved_battery=$(cat "$POWER_STATE_DIR/battery" 2>/dev/null)

# The laptop battery, the way omarchy-battery-status picks it: a battery_ device
# that is a power supply (a wireless mouse's battery is not).
device=""
while read -r path; do
  if upower -i "$path" 2>/dev/null | grep -qE '^\s*power supply:\s+yes'; then device=$path; break; fi
done < <(upower -e 2>/dev/null | grep '/battery_')

# Readings: Omarchy's scripts when present, else the same values from upower,
# powerprofilesctl and /proc, in the same shape.
if command -v omarchy-battery-status >/dev/null; then
  battery=$(omarchy-battery-status --shell 2>/dev/null | kv)
elif [[ -n $device ]]; then
  battery=$(upower -i "$device" | awk -F': *' '
    function trim(x) { gsub(/^[ \t]+|[ \t]+$/, "", x); return x }
    { k = trim($1); v = trim($2) }
    k == "percentage" { sub(/%/, "", v); printf "percentage\t%d%%\n", v + 0.5 }
    k == "state" { print "state\t" v }
    k == "energy-rate" { sub(/ W/, "", v); printf "rate\t%sW\n", (v + 0 >= 10 ? sprintf("%d", v + 0.5) : sprintf("%.1f", v)) }
    k == "energy-full" { sub(/ Wh/, "", v); printf "size\t%dWh\n", v + 0.5 }
    k == "charge-cycles" && v + 0 > 0 { print "cycles\t" v }
    k == "charge-start-threshold" { start = v } k == "charge-end-threshold" { end = v }
    k == "charge-threshold-supported" { supported = v }
    k ~ /^time to (empty|full)$/ { split(v, t, " "); m = (t[2] ~ /hour/ ? t[1] * 60 : t[2] ~ /min/ ? t[1] : t[1] / 60)
      printf "time\t%s\n", (m >= 60 ? sprintf("%dh %dm", m / 60, m % 60) : sprintf("%dm", m)) }
    END { if (supported == "yes" && end != "") { sub(/%/, "", start); print "threshold\t" (start != "" ? start "-" : "") end } }' | kv)
else
  battery='{}'
fi

if command -v omarchy-powerprofiles-list >/dev/null; then
  profiles=$(omarchy-powerprofiles-list --active-state 2>/dev/null |
    jq -Rn '[inputs | select(length > 0) | split("\t") | {name: .[0], active: (.[1] == "1")}]')
else
  source "$(dirname "$0")/ppd.sh"
  profiles=$(ppd_list) || profiles=$(powerprofilesctl list 2>/dev/null | sed -nE 's/^(\*?) *([a-z-]+):$/\2\t\1/p' |
    jq -Rn '[inputs | split("\t") | {name: .[0], active: (.[1] == "*")}] | sort_by({"power-saver": 0, balanced: 1, performance: 2}[.name] // 3)')
fi

if command -v omarchy-system-stats >/dev/null; then
  system=$(omarchy-system-stats 2>/dev/null | kv)
else
  read -r _ a b c idle rest < /proc/stat; t1=$((a + b + c + idle)); i1=$idle; sleep 0.25
  read -r _ a b c idle rest < /proc/stat; t2=$((a + b + c + idle)); i2=$idle
  system=$(awk -v busy=$(( (t2 - t1 - (i2 - i1)) * 100 / (t2 - t1 > 0 ? t2 - t1 : 1) )) '
    /^MemTotal:/ { total = $2 } /^MemAvailable:/ { avail = $2 }
    END { printf "cpu\t%d%%\nmemory\t%.1fGB / %.0fGB\n", busy, (total - avail) / 1048576, total / 1048576 }' /proc/meminfo | kv)
fi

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
