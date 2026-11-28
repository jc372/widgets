# Widgets — agent instructions

Widgets is a collection of KDE Plasma 6 widgets maintained by jc. Several widgets are inspired by Omarchy
and reuse its scripts when available. The current checkout uses the GitHub repository
`jc372/widgets`.

Shared rules for all projects come from the AIShare `RULES.md` in your user-level context. This file adds only what is
specific to this project and wins where it is more specific.

## Build, run, test

    scripts/check.sh [widget...]          # loads each widget in plasmawindowed; fails on QML errors in the journal
    scripts/install.sh --link [widget...] # dev install: symlink into ~/.local/share/plasma/plasmoids
    systemctl --user restart plasma-plasmashell.service   # reload the panel after an edit
    scripts/package.sh [widget...]        # dist/<widget>-<version>.plasmoid
    scripts/package-native.sh {source|arch|deb|rpm} TAG [out] [all|shrew]
    scripts/release.sh [--final] [--native-dir DIR] [tag]    # GitHub release with individual packages and the installer bundle

`check.sh` needs a running Plasma session. Screenshots don't work from an agent under KWin (no wlr screencopy, and
the KWin screenshot D-Bus interface is restricted), so visual checks are the user's. Say so in your report.

## Project rules

- **Omarchy's scripts do the work.** Read the data they write and act through their commands. Don't parse
  provider credentials or call provider APIs yourself. When behaviour should match Omarchy, read its shell plugin
  (`/usr/share/omarchy/shell/plugins/<name>/`, or upstream) and follow it.
- **Two modes, one widget.** `contents/code/env.sh` picks `omarchy` (the machine's install) or `kde` (the bundled
  copy in `vendor/omarchy` plus the stand-ins in `vendor/kde-bin`). Every Omarchy command in the QML goes
  through `code/run.sh`. Test both modes; `AGENTS_MODE=kde` forces KDE mode.
- **Never edit `vendor/omarchy/` by hand.** Update it with `scripts/vendor-omarchy.sh <commit>` and keep its
  LICENSE, NOTICE and COMMIT. KDE behaviour goes in `vendor/kde-bin/` (ours) or the widget itself.
- **KDE mode stays minimal:** plain Plasma and freedesktop tools (`notify-send`, `xdg-open`, the default
  terminal, `upower`, power profiles over D-Bus). Don't assume a distro's CLI wrappers exist: Bazzite has no
  `powerprofilesctl`. Prefer the D-Bus interface Plasma itself uses. No Omarchy theming. Hide features that only make sense on Omarchy.
- **Unofficial:** don't use Omarchy's logo or present the widgets as Omarchy's own.
- **Destructive actions confirm in the UI first** (sign-out/remove).
- **Shell quoting:** commands pass through the Plasma5Support `executable` engine (`sh -c`) and often through
  `omarchy-launch-floating-terminal-with-presentation` (a second `bash -c`). Quote every user-supplied value with
  `sq()` at each level.
- **Each widget gets its own version** in `metadata.json` `KPlugin.Version`. Bump it for every release.
- **Adding a widget:** a new `plasmoids/<name>/` folder shows up in the installer's checklist and the release by
  itself. Its `KPlugin.Name` and `KPlugin.Description` are what users read there, so write the description
  for someone choosing whether to install it. The checklist numbers follow the folder order.
- `install.sh` runs under `set -e`: `((x = 0))` returns false and ends the script, so assign with `x=$((...))`.
  Test the checklist through a pty with whole key sequences per write (arrow keys are 3 bytes).
- Plasmoid ids are `com.github.jc372.<name>`. The folder is `plasmoids/<name>`.
- A widget that only makes sense with some tool sets `"X-JC372-Requires": "<command>"` in its metadata;
  `install.sh` lists it as unavailable where that command is missing (Tailscale needs `tailscale`). A widget
  whose requirement is an `omarchy-*` command is Omarchy-only: the installer doesn't offer it at all without
  Omarchy, and native packages (`packaging/install-files.sh`) leave it out.
- A new or niche widget sets `"X-JC372-DefaultOff": "true"`: the checklist leaves it unchecked on a first
  install and a non-interactive run skips it, unless it's already installed, named, or `--all` is passed.
  New widgets start off by default until jc turns them on.
- A widget with its own window (Shrew's dashboard) sets `"X-JC372-WindowTitle"` and `"X-JC372-WindowIcon"`:
  `install.sh` installs the icon as `<id>`, a hidden `<id>.desktop`, and a KWin rule (group `<id>` in
  `kwinrulesrc`, listed in `General/Order`) so plasmashell's window with that exact title shows the icon in the
  taskbar. The window's `title` and the metadata title must match.
- `vendor/kde-bin/mise` is load-bearing on machines without Omarchy: it installs mise, normalises
  `MISE_MINIMUM_RELEASE_AGE`, stays off the real mise's PATH, and passes shim names through. Replay the sign-in's
  install-then-login sequence in a fresh `HOME` after changing it.
- Don't name QML properties `id`, `state` or `top`; these collide with built-ins. Items inside
  `fullRepresentation` aren't reachable from the root scope, so drive them with bindings.
- **Plasma restarts:** at most one per `install.sh` run, through `restart_plasma` (it clears systemd's start-rate
  counter first). Several quick restarts hit systemd's limit and leave the user with no panel; this happened on
  2026-11-27. Never chain `systemctl --user restart plasma-plasmashell` without `reset-failed`.
  Some sessions run plasmashell outside `plasma-plasmashell.service` (its MainPID isn't the running shell);
  `restart_plasma` then quits it with `kquitapp6` and starts a new one with `kstart`, since restarting the unit
  would leave the old shell running the old widgets.
- **Tray-first:** widgets are system-tray items (`X-Plasma-NotificationArea`). The tray owns visibility; widgets
  only set `Plasmoid.status` (Passive when there's nothing to show). In the tray, show icons only and no title in
  the popup header (`inTray`).
- **Two icon paths:** every icon change needs both the Nerd Font glyph (Omarchy machines) and the fallback
  (`Kirigami.Icon`, used where the font is missing, e.g. Bazzite). Test the fallback by forcing `hasNerdFont`
  false and saving the item with `grabToImage` from `plasmawindowed`. An icon drawn in QML (Shrew's `ShrewIcon`)
  uses no font, so it has one path; render it offscreen at 22/32/48 px on a dark and a light panel instead.
- `check.sh` greps the journal by id and repo path; a `--link` install logs its repo path, not its id.
- **Nothing private ships.** Packages and archives hold only git-tracked files (`git ls-files`; outside a git
  checkout, files on disk minus caches and editor leftovers), with owner `0:0` in tars and no UID/GID fields in
  zips (`zip -X`). The installer bundle leaves out `docs/STATE.md`. Screenshots use sample data (documentation
  IP ranges, `example`/`demo` names) and carry no text or time chunks. Don't write a maintainer's hostname,
  serial numbers or personal hardware telemetry into the repo; describe the machine by model in the test table.
  `scripts/doctor.sh` masks the home directory, user, host, emails and IPs across its whole report.

## Where things are

- `plasmoids/<name>/metadata.json` — widget id, name, version
- `plasmoids/<name>/contents/ui/main.qml` — the widget
- `plasmoids/<name>/contents/config/main.xml` — its saved settings
- `plasmoids/<name>/contents/code/*.sh` — helpers the widget runs (e.g. `agents/contents/code/state.sh` gathers
  records, default agent, add-check and desktop apps as one JSON)
- `plasmoids/power/contents/code/state.sh` — battery, profiles, system stats and UPower history as one JSON
- `plasmoids/agents/contents/code/env.sh`, `run.sh` — the omarchy/kde mode switch
- `plasmoids/agents/contents/vendor/omarchy/` — Omarchy's agent scripts, copied by `scripts/vendor-omarchy.sh`
- `plasmoids/agents/contents/vendor/kde-bin/` — our stand-ins for Omarchy desktop helpers
- `plasmoids/power/contents/code/profile.sh`, `paths.sh`, `ppd.sh` — set and remember per-source profiles
- `plasmoids/tailscale/contents/code/state.sh`, `action.sh` — tailscale status and actions as JSON
- `plasmoids/update/contents/code/check.sh` — Omarchy's update check as JSON
- `docs/TESTING.md` — the manual test checklist
- `scripts/` — install (with the checklist), check, package, release, vendor, doctor
- `dist/` — built packages (gitignored)

## Tools

| Tool | Last used | Env var for its path | Notes |
|---|---|---|---|
| Plasma (plasmashell, plasmawindowed, kpackagetool6) | 6.8.0 | — | on PATH |
| Omarchy agent scripts | upstream `65d3982` (2026-11-24) | — | system `/usr/bin/omarchy-*`, or bundled |
| python3 | 3.11+ | — | the bundled collectors |
| jq, zip | system | — | on PATH |

## Tool settings

| Env var / setting | Default | Set it when / to |
|---|---|---|
| Widget config `refreshIntervalSec` (agents) | 900 | how often the updater runs; 180 is used near a limit |
| Widget config `hiddenAgents` (agents) | empty | written by the widget when an agent is removed |
| Widget config `showPercentage`, `showRate` (power) | true, true | what the panel label shows |
| Widget config `autoSwitch` (power) | true | off if Plasma's Energy Saving settings should set profiles on plug/unplug |
| Widget config `historyHours`, `graph` (power) | 1, `rate` | graph window and kind; set from the popup |
| Widget config `startPage` (monitor) | `overview` | the tab the dashboard opens on (any page key but `diskmap`) |
| Widget config `processView`, `coreView`, `sensorView` (monitor) | `heatmap`, `bars`, `bars` | default views; also set from the dashboard's View menu |
| Widget config `refreshMs` (monitor) | 2000 | sampling interval while the dashboard is open |
| Widget config `hiddenSensors` (monitor) | empty | temperature sensors (display names) left out of every view and the alert; written by the dashboard's Hide/Show |
| `XDG_DATA_HOME` | `~/.local/share` | where `install.sh` installs widgets |
| `AGENTS_MODE` | auto | set to `kde` to force the bundled scripts on an Omarchy machine |

Per-machine values (paths, URLs) are set on each machine and never committed.

## State

Current state and open work: `docs/STATE.md`. Update it when you change the state.
