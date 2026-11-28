# Power profiles over D-Bus: the interface power-profiles-daemon and tuned-ppd (Fedora,
# Bazzite) both provide, and the one Plasma itself uses; it doesn't need powerprofilesctl.
#   ppd_list    [{name, active}] on stdout, or exit 1
#   ppd_set <profile>
ppd_specs=("org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles"
           "net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles")
ppd_list() {
  local spec profiles active
  for spec in "${ppd_specs[@]}"; do
    set -- $spec
    profiles=$(busctl --system --json=short get-property "$1" "$2" "$3" Profiles 2>/dev/null) || continue
    active=$(busctl --system get-property "$1" "$2" "$3" ActiveProfile 2>/dev/null | sed -E 's/^s "(.*)"$/\1/')
    jq -c --arg active "$active" '[.data[] | .Profile.data | {name: ., active: (. == $active)}]
      | sort_by({"power-saver": 0, balanced: 1, performance: 2}[.name] // 3)' <<<"$profiles" && return 0
  done
  return 1
}
ppd_set() {
  local spec
  for spec in "${ppd_specs[@]}"; do
    set -- $spec
    busctl --system set-property "$1" "$2" "$3" ActiveProfile s "$profile_to_set" 2>/dev/null && return 0
  done
  command -v powerprofilesctl >/dev/null && powerprofilesctl set "$profile_to_set"
}
