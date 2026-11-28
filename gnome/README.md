# GNOME indicators

Same four widgets as the Plasma applets, for a GNOME desktop.

    Widget    GNOME front-end                                  Collector reused
    Shrew     panel readout (CPU · memory), menu with details  plasmoids/monitor/contents/code/sample.py
    Tailscale status label, peers, exit node, up/down          plasmoids/tailscale/contents/code/{state,action}.sh
    Power     battery or profile label, profile switching      plasmoids/power/contents/code/{state,profile}.sh
    Agents    count of signed-in agents, per-account limits    plasmoids/agents/contents/code/state.sh

## Why it looks like this

Plasma applets are QML running inside plasmashell; GNOME Shell cannot host them. What *is* portable is
the measurement layer: every collector is a plain bash or python script that prints JSON, with no Plasma
API in it. So the GNOME port reuses those scripts verbatim and only rebuilds the UI.

That keeps one implementation of every reading. If a collector changes for KDE, it changes for GNOME.

## Install

    gnome/install.sh              # installs to ~/.local/share/gnome-shell/extensions and enables it
    gnome/install.sh --no-enable  # install only
    gnome/install.sh --uninstall  # remove

`install.sh` copies the collector scripts out of `plasmoids/*/contents/code` into the extension's `bin/`
directory. It reads `plasmoids/` and never writes to it, so the KDE widgets and their packaging are
untouched by a GNOME install.

Requirements: GNOME Shell 46-48, `python3` (Shrew's sampler). The Shrew dashboard itself is still the Qt
window, so "Open Shrew dashboard" needs `plasmawindowed` (package `plasma-workspace`); the panel readout
and its menu work without it.

## Notes

- Tailscale actions follow the same rule as the KDE widget: changing state needs root or Tailscale's
  operator permission (`tailscale set --operator=<user>`); the menu reports what happens.
- Agents shows what the collector reports; signing in is still the Plasma widget's flow.
- Omarchy Update is not ported: it only exists on Omarchy and needs Omarchy's commands.
