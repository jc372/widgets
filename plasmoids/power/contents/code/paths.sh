# Where the remembered AC/battery profiles live: Omarchy's place when Omarchy manages
# them, else the widget's own.
if command -v omarchy-powerprofiles-set >/dev/null; then
  POWER_STATE_DIR="${OMARCHY_POWERPROFILES_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/powerprofiles}"
else
  POWER_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/com.github.jc372.power"
fi
