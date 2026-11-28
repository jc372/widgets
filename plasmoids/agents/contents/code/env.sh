# Sourced by the widget's scripts. Picks which Omarchy agent scripts to use:
#   omarchy  the machine's own Omarchy install (when present)
#   kde      the copies bundled in ../vendor/omarchy, with KDE stand-ins in ../vendor/kde-bin
# AGENTS_MODE=kde forces the bundled copies, for testing on an Omarchy machine.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
system_omarchy=${OMARCHY_PATH:-/usr/share/omarchy}
if [[ ${AGENTS_MODE:-} != kde ]] && command -v omarchy-agent-usage-update >/dev/null \
   && [[ -d $system_omarchy/shell/plugins/agents && $system_omarchy != "$here/vendor/omarchy" ]]; then
  export AGENTS_MODE=omarchy
  export OMARCHY_PATH=$system_omarchy
  AGENTS_ASSETS=$OMARCHY_PATH/shell/plugins/agents/assets
else
  export AGENTS_MODE=kde
  export OMARCHY_PATH=$here/vendor/omarchy
  # Without Omarchy's own bin dir and its helpers on PATH, the bundled ones come first.
  PATH=$(tr ':' '\n' <<<"$PATH" | grep -vx "${OMARCHY_PATH}/bin" | paste -sd:)
  # CLIs installed by mise (and mise itself) when the sign-in had to install them. Added even
  # before they exist: a first sign-in installs mise and the CLI, then runs the CLI.
  mise_data=${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}
  for d in "$HOME/.local/bin" "$mise_data/shims"; do
    [[ ":$PATH:" != *":$d:"* ]] && PATH="$PATH:$d"
  done
  export PATH="$here/vendor/kde-bin:$OMARCHY_PATH/bin:$PATH"
  AGENTS_ASSETS=$OMARCHY_PATH/shell/plugins/agents/assets
  # A .plasmoid install may drop the executable bit.
  for f in "$OMARCHY_PATH"/bin/* "$here"/vendor/kde-bin/*; do [[ -x $f || $f == *.md ]] || chmod +x "$f" 2>/dev/null; done
fi
export AGENTS_ASSETS
