# Omarchy Plasma widgets — agent instructions

KDE Plasma 6 widgets (plasmoids) that bring Omarchy desktop features into a Plasma session running on an Omarchy
machine. They call Omarchy's own scripts and never reimplement them. Repo `jc372/omarchy-plasma-widgets`, owned by
jc.

Shared rules for all projects come from the AIShare `RULES.md` in your user-level context. This file adds only what is
specific to this project and wins where it is more specific.

## Build, run, test

    scripts/check.sh [widget...]          # loads each widget in plasmawindowed; fails on QML errors in the journal
    scripts/install.sh --link [widget...] # dev install: symlink into ~/.local/share/plasma/plasmoids
    systemctl --user restart plasma-plasmashell.service   # reload the panel after an edit
    scripts/package.sh [widget...]        # dist/<widget>-<version>.plasmoid

`check.sh` needs a running Plasma session. Screenshots don't work from an agent under KWin (no wlr screencopy, and
the KWin screenshot D-Bus interface is restricted), so visual checks are the user's. Say so in your report.

## Project rules

- **Omarchy is the source of truth.** Read data that Omarchy's scripts write and act through Omarchy's commands
  (`omarchy-agent*`, `omarchy-default-agent`, `omarchy-launch-*`). Don't parse provider credentials or call
  provider APIs yourself. When behaviour should match Omarchy, read its shell plugin in
  `/usr/share/omarchy/shell/plugins/<name>/` (README, Panel.qml) and follow it.
- **Don't redistribute Omarchy assets.** Load icons from `/usr/share/omarchy/...` at runtime.
- **Unofficial:** don't use Omarchy's logo or present the widgets as Omarchy's own.
- **Destructive actions confirm in the UI first** (sign-out/remove).
- **Shell quoting:** commands pass through the Plasma5Support `executable` engine (`sh -c`) and often through
  `omarchy-launch-floating-terminal-with-presentation` (a second `bash -c`). Quote every user-supplied value with
  `sq()` at each level.
- **Each widget gets its own version** in `metadata.json` `KPlugin.Version`. Bump it for every release.
- Plasmoid ids are `com.github.jc372.<name>`. The folder is `plasmoids/<name>`.

## Where things are

- `plasmoids/<name>/metadata.json` — widget id, name, version
- `plasmoids/<name>/contents/ui/main.qml` — the widget
- `plasmoids/<name>/contents/config/main.xml` — its saved settings
- `plasmoids/<name>/contents/code/*.sh` — helpers the widget runs (e.g. `agents/contents/code/state.sh` gathers
  records, default agent, add-check and desktop apps as one JSON)
- `scripts/` — install, check, package
- `dist/` — built packages (gitignored)

## Tools

| Tool | Last used | Env var for its path | Notes |
|---|---|---|---|
| Plasma (plasmashell, plasmawindowed, kpackagetool6) | 6.8.0 | — | on PATH |
| Omarchy agent scripts | Omarchy as of 2026-11 | — | `/usr/bin/omarchy-*` |
| jq, zip | system | — | on PATH |

## Tool settings

| Env var / setting | Default | Set it when / to |
|---|---|---|
| Widget config `refreshIntervalSec` (agents) | 900 | how often the updater runs; 180 is used near a limit |
| Widget config `hiddenAgents` (agents) | empty | written by the widget when an agent is removed |
| `XDG_DATA_HOME` | `~/.local/share` | where `install.sh` installs widgets |

Per-machine values (paths, URLs) are set on each machine and never committed.

## State

Current state and open work: `docs/STATE.md`. Update it when you change the state.
