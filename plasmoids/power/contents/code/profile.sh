#!/bin/bash
# profile.sh <ac|battery> [power-saver|balanced|performance]
# Sets the power profile and remembers it for that power source; with no profile,
# applies the one remembered for it. Uses Omarchy's omarchy-powerprofiles-set when the
# machine has it (sharing Omarchy's memory of the choice), else powerprofilesctl.
source=${1:?Usage: profile.sh <ac|battery> [profile]}
profile=${2:-}
[[ $source == ac || $source == battery ]] || { echo "profile.sh: ac or battery, not $source" >&2; exit 1; }
if command -v omarchy-powerprofiles-set >/dev/null; then
  exec omarchy-powerprofiles-set "$source" ${profile:+"$profile"}
fi
dir="$(dirname "$0")"; source "$dir/paths.sh"
if [[ -z $profile ]]; then
  [[ -r $POWER_STATE_DIR/$source ]] || exit 0
  profile=$(<"$POWER_STATE_DIR/$source")
fi
source "$dir/ppd.sh"
profile_to_set=$profile ppd_set || exit 1
mkdir -p "$POWER_STATE_DIR" && echo "$profile" >"$POWER_STATE_DIR/$source"
