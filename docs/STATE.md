# State

As of: 2026-11-27

## Working

- **Power 1.3.2** adds a Keep Screen On toggle and a brightness slider for the
  built-in display. Both use Plasma's power controls. Package contents were
  verified. Testing in a running Plasma session is pending.

- **Pixel Voyage 2.0.0** is a standalone KDE Plasma 6 lock-screen wallpaper under
  `wallpapers/pixel-voyage/`. Its 96-second loop includes a synchronized constellation barrage, a rotating
  Earth fracture, galaxy bursts, and a starship jump to warp. On Bazzite 45 with Plasma 6.8.3, a clean per-user
  install preserved all nine runtime files. Offscreen Qt verified the Earth split, galaxy bursts, and starship
  sequences. Version 2.0.0 adds the Word setting (empty shows the OS name and the time); it ran in
  `kscreenlocker_greet --testing` on CachyOS with Plasma 6.8.3 for three minutes with no QML errors.
  Unlocking from a real lock is still to be checked.

- **agents 1.0.0** loads in plasmawindowed and in the panel with no QML errors (Plasma 6.8.0, Omarchy, aarch64).
  - Shows usage meters and reset countdowns from Omarchy's records, with today's tokens, prompts and sessions.
  - The panel shows the robot glyph and the highest limit percentage.
  - `state.sh` returns records, the default agent, the add-check and desktop apps in about 0.2 s.
  - `omarchy-launch-tui` and `omarchy-launch-floating-terminal-with-presentation` work under KWin, not only Hyprland.
  - Two-level quoting of account names was tested with an apostrophe (`Jo's Work`).
  - The terminal button opening Codex was confirmed by the user.

- **power 1.0.0** loads with no QML errors and is on the panel.
  - `state.sh` returns battery, profiles, saved AC/battery profiles, stats and about 110 UPower history points per
    hour, in about 0.7 s.
  - `omarchy-powerprofiles-set battery power-saver` runs under KDE (exit 0, profile and saved state unchanged).

- **KDE mode** (no Omarchy), tested here with every `omarchy-*` command removed from PATH:
  - Agents: the bundled updater writes the same Claude/Codex records as Omarchy's install (exit 0, empty stderr).
    `state.sh`, `omarchy-agent-account-list`, `omarchy-i18n` and the default-agent stand-in also work.
  - Power: the upower, powerprofilesctl and /proc fallbacks give the same readings as Omarchy's scripts.
    `profile.sh` sets and remembers profiles in `~/.local/state/com.github.jc372.power/`.
- `ebott9066` tests on Bazzite; see `agents/REGISTRY.md`.

- **Local model servers** (agents 1.1.0): `local.sh` detect, probe, add, list and remove were tested against a
  stand-in OpenAI-compatible server on port 8080. opencode 2.4.2 accepts the launch-time provider
  (`OPENCODE_CONFIG_CONTENT`, with `--standalone`); `opencode models` lists `local/<model>`. Not yet tested: a real
  llama-server or Ollama, or a chat session through it.
- **install.sh** installs or upgrades, reloads Plasma, and adds missing widgets to the first panel. The add step was
  dry-run here, because both widgets were already on the panel.
- **Installer checklist** (2026-11-27): with no names, in a terminal, `install.sh` shows a tick list (description,
  installed/new/update status, unavailable ones greyed). Tested through a pty with a stubbed kpackagetool6, on a
  PATH without Omarchy: arrows, j/k, wrap-around, space, number keys, a/n, q, first-install defaults; `--all`,
  `--list`, numbered args, non-terminal runs and an all-skipped pick. Not yet run for real on Bazzite.
- **Releases:** `scripts/release.sh` publishes one `.plasmoid` per widget with notes from each `metadata.json`.

- **mise stand-in** (`vendor/kde-bin/mise`): Omarchy's sign-in installs missing agent CLIs with mise. Without mise
  the stand-in offers, in the sign-in terminal, to install it (`curl https://mise.run | sh`). Tested with mise
  hidden: `mise where` says not installed without prompting, no terminal gives a message, and answering n skips.
  **Not tested: answering y** (the mise download and the CLI install after it).

- **Power profiles without powerprofilesctl** (power 1.1.2): read and set over D-Bus
  (`org.freedesktop.UPower.PowerProfiles`, else `net.hadess.PowerProfiles`), which power-profiles-daemon and
  tuned-ppd (Bazzite) both provide. Tested here with `powerprofilesctl` and Omarchy hidden. ebott9066's report:
  the buttons were missing on Bazzite, most likely because Bazzite ships no `powerprofilesctl`.
- **mise release age** (agents 1.1.2): newer mise rejects `MISE_MINIMUM_RELEASE_AGE=0`, which Omarchy's sign-in
  sets ("use an integer with s, m, M, d, w"). The stand-in turns a bare number into days (`0d`) as its first step,
  before mise's installer runs (1.1.1 unset it too late, so the first install still failed). Tested against a mock
  of the stricter mise. ebott9066 hit this on Bazzite.

- **CLI not found after its install** (agents 1.1.3): on a first sign-in, mise's shims folder didn't exist yet when
  the widget built PATH, so `codex login` failed ("env: codex: No such file or directory"). PATH now always includes
  `~/.local/bin` and mise's shims, and the stand-in runs `mise reshim` after `use`/`install`. Replayed the
  sign-in's install-then-login sequence in a fresh home against a mock mise.

- **Shims pointing at the stand-in** (agents 1.1.4): mise wrote Codex's shim as a link to the `mise` it found on
  PATH, which was the stand-in, so `codex login` became `mise login` ("unknown command login"). The stand-in now
  passes its start name to the real mise (`exec -a`), which repairs existing shims, and runs mise with its own folder
  off PATH, so new shims point at mise itself. Tested with the real mise here: a shim linked to the stand-in runs
  `codex --version`.

- **tailscale 1.0.0**: loads on the panel with no errors. With the popup open it rendered 10 online machines and 2
  exit-node options. `state.sh` reads status, machines, exit nodes, Taildrop and accounts. A no-op
  `action.sh exitnode ''` succeeded (this user is already the operator). Not tried: connect/disconnect, switching
  exit node or account, Taildrop sending, the operator prompt, login.
- **update 1.0.0** (Omarchy only): loads; `check.sh` returns `available: false` here (up to date). Hidden while there
  are no updates. Not tried: the update flow itself (no update was waiting).
- **install.sh** added Tailscale and Omarchy Update to the panel here (the add-to-panel path, run for real), and skips
  widgets whose `X-JC372-Requires` command is missing.

- **System tray** (agents 1.2.0, power 1.2.0, tailscale 1.1.0, update 1.1.0): all four are tray entries, with
  Configure pages. `install.sh` enables them in the tray, moves panel copies into it, and keeps entries the user
  disabled. Tested here: moved from the panel to the tray, all four load in the tray with no log errors, a second run
  changed nothing, and a disabled Omarchy Update stayed disabled.
- **install.sh restart bug, fixed:** each run used to restart Plasma twice. Several runs in a row hit systemd's limit
  and left Plasma stopped (it happened here once; restored with `reset-failed` + `start`). Now there's one restart
  per run, with `reset-failed` first. Three runs back to back left Plasma running.

- **System Monitor 1.2.1** adds a tray launcher and hover preview with CPU, RAM, GPU and the hottest sensor.
  Overview shows six clickable history cards with links to the CPU, process, hardware, storage and disk map views.
  Process CPU and memory heatmaps size tiles by measured usage and color them by relative intensity. The disk
  map measures allocated space and opens child directories.
  The dashboard reads Linux counters and hardware telemetry as a normal user. CPU temperatures use one
  package or die reading where available, with a hottest-core fallback. Numbered thermal probes are grouped
  by component and alerts still use individual thresholds. The Hardware list sorts by name and colors each
  reading by its margin to the reported limit. The Zenbook reports 14 component readings. Fan speeds appear
  on Overview and Hardware, with unreadable fan inputs behind a collapsed disclosure. Fan reads run separately
  to keep controller timeouts from blocking the live dashboard. A sensor at its
  exposed hardware limit changes the tray status and shows a dashboard warning. Full sampling only runs
  when the dashboard is visible and live. A smaller sample runs every 30 seconds for the tray.
  Verified the sampler on the Zenbook, rendered the dashboard pages offscreen, and verified the applet
  handled a tray expansion, opened the dashboard and received data in an isolated Plasma session. The Adreno
  exposes current and maximum clock and GPU temperature. Utilization is unavailable on this driver.
  The Graphics tab shows independent charts and available telemetry for each adapter. AMD sysfs, Intel Xe,
  and NVIDIA nvidia-smi parsing are fixture-tested. Physical x86 adapters remain unverified.
  Laptops get a Power tab and Overview battery reading with UPower battery history and a Linux sysfs fallback.
  The standalone window follows the live Qt system palette, including light/dark mode and the accent.
  Every sampler call runs under `timeout` (12 s), so a sysfs read that hangs on stuck firmware can't leave a
  request pending and freeze the widget. The Power data reports a battery problem when a power-supply read
  times out or the battery claims under 0.5 W while discharging (the Zenbook's `qcom_battmgr` froze at 0.037 W on
  2026-11-28); the dashboard shows it in the warning line. Off by default in the installer.
- **System Monitor 1.3.0** (2026-11-28): tabs reordered to Overview, Processes, CPU & Memory, GPU, Power, Storage,
  Disk Map, Network, Sensors (Network split out of Storage; Hardware renamed Sensors; Power hidden without a battery).
  Overview is graph cards for CPU, memory, each GPU, battery (live draw charted every sample from sysfs), disk,
  network and the hottest sensor, plus uptime/load/processes/swap tiles. GPU page: a section per GPU with separate
  utilization (or "time above idle clock", estimated from devfreq `trans_stat` where the driver reports no
  utilization), clock and temperature charts, a time-at-each-clock bar chart, and every reading in its own box.
  More graphs: per-core charts or bars, memory composition bar, pressure bars, per-disk and per-interface charts,
  filesystem and temperature bars. View options (open-on tab, processes heatmap/list, cores graphs/bars,
  temperatures bars/list, interval) are saved in the widget config, set from a View menu or Configure….
  The battery model (some firmware reports a bare number) moved from beside the wattage into the details as "Battery
  model"; the signed hwmon battery power channel shows as a positive draw with its direction.
  Verified: every page rendered offscreen with real samples at 1120 and 700 px, two GPUs (the second synthetic,
  NVIDIA-shaped) laid out without overlap, `check.sh` ok, Plasma reload with no widget errors. Not checked: the
  dashboard inside Plasma's own style (the offscreen renders use Material), and a real second GPU.
- **System Monitor 1.4.0** (2026-11-28): `sample.py --system` (once per dashboard open, ~0.2 s) reads OS, kernel,
  desktop/Plasma/Qt versions, packages, last update, firmware (vendor, version, UEFI, Secure Boot), machine, disks and
  the CPU. ARM kernels have no CPU "model name", so the name comes from the device-tree SoC (`qcom,glymur` →
  "Snapdragon X2 Elite (glymur)") or the implementer code; cores count (package, cluster, core) since core ids
  restart per cluster. Overview gets a "This computer" summary; a new System tab (last) shows OS, hardware and
  firmware tables, a core-cluster clock chart and "Copy details". Disk Map: live sampling pauses while it's open
  (it only reads the disk on demand); opening a folder or going up reuses a scan from the last 30 s, Rescan always
  scans (tested with a stub scanner: reuse, trailing slash, rescan, expiry).
- **System Monitor 1.4.1**: performance and efficiency cores. `--system` reports `coreTypes` from Intel's
  `/sys/devices/cpu_core|cpu_atom/cpus`, else ARM `cpu_capacity`, else differing `cpuinfo_max_freq` (the fastest
  value is "performance"). The CPU page shows a legend, groups the core graphs (performance first, violet;
  efficiency, green) and marks bars P/E in those colours. Zenbook: 12 P (capacity 1024, 4.45 GHz) + 6 E (619,
  3.61 GHz). Intel hybrid path not tested on hardware.
- **System Monitor 1.5.0**: the panel icon is a drawn live meter (`ui/MeterIcon.qml`): bars for CPU, memory and the
  hottest sensor against its limit, a rising staircase before the first reading, the third bar in the theme's
  negative colour at a temperature limit. Drawn, so it doesn't depend on the Nerd Font (no glyph/fallback pair);
  it only redraws when a sample arrives (every 30 s with the dashboard closed). `Plasmoid.icon` stays
  `utilities-system-monitor` for the tray's settings list. Rendered offscreen at 22/32/48 px on dark and light.
  CPU cores default to bars.
- **Owl 1.6.0** (System Monitor renamed, folder/id unchanged): jc chose the name and owl character. Tray icon
  `ui/OwlIcon.qml`: an owl face in vector shapes, left pupil sized by CPU, right by memory, pupils and beak in the
  negative colour at a temperature limit (replaces the bar meter, which read as signal strength). Window icon
  `icons/owl.svg` (colour owl, chest feathers drawn as a graph), also `Plasmoid.icon`. The dashboard window is
  plasmashell's (app id `org.kde.plasmashell`), so install.sh adds a KWin desktop-file rule keyed on the title
  "Owl — System Monitor". Rule writing tested in a sandbox config for the `Order` and older `rules` formats.
  Not yet seen: the taskbar showing the owl with the dashboard open.

- **Shrew 1.7.0**: renamed Owl while retaining the monitor widget ID and settings. The tray and dashboard
  header share a vector shrew profile. Its whiskers track CPU and memory use, and its outline and whiskers
  use the theme's alert color at a sensor limit. The installed KWin desktop entry uses a matching color SVG.
  The dashboard and icon were tested offscreen at 22, 32 and 48 px on light and dark backgrounds.
- **Shrew 1.8.0**: drive health. `sample.py --smart` reads SMART through UDisks (`GetManagedObjects` plus
  `SmartGetAttributes`), no root: NVMe health log (wear, spare vs threshold, temperature vs warning/critical,
  data read/written, power-on hours, power cycles, unsafe shutdowns, media errors, error log, busy time, time
  above warning temperature, critical warnings) and ATA attributes (UDisks' pretty units converted: ms → h,
  mK → °C, sectors). A drive "needs attention" on a critical warning, media errors, spare at threshold, ≥90%
  wear, SMART failing, bad sectors or failing attributes. Read on dashboard open and on the Storage page when
  over 5 minutes old (~40 ms, no drive scan). Storage page: a health panel per drive (badge, wear/spare/
  temperature bars, counter tiles, all ATA attributes behind a disclosure); the Overview disk card says
  "drive health OK" / "drive needs attention". Verified on the test laptop's NVMe SSD; the ATA path only against mocked UDisks replies, not a real SATA drive.
- **Shrew 1.9.0** (2026-11-28): hide a misbehaving temperature sensor. A Super I/O header with nothing connected
  can report a bogus reading: on an ASUS Z890 board, nct6799 `AUXTIN3` reads 127 °C (its register maximum, also
  its `crit`, so it raised the alert) and flips to 107 °C, so no fixed value can filter it automatically. Click,
  right-click or long-press a sensor on the Sensors page, in bars or list view, to hide it; a "Hidden:" row there shows it
  again, and Configure… → Views lists hidden sensors with "Show all". Saved as `hiddenSensors` (display names, so a
  grouped entry such as CPU hides as one). Hidden sensors are left out of the Sensors page, the Overview's hottest
  sensor and its trend, the tray tooltip, the warning banner and the tray icon's alert. Tested by loading
  `MonitorWindow.qml` offscreen with a live snapshot from that board: hide drops the sensor and clears the alert,
  show restores both, and the Sensors page renders the Hidden row. Not yet seen in the panel: the right-click menu
  and the tray's alert clearing.
- **install.sh restart** (2026-11-28): on the CachyOS desktop, plasmashell runs outside `plasma-plasmashell.service`,
  so restarting the unit started a second shell that exited at once, and the old one kept the old widgets while
  the install reported success. `restart_plasma` now restarts the unit only when its MainPID is the running shell;
  otherwise it quits the shell (`kquitapp6`), waits for it to exit and starts a new one (`kstart`, else `setsid`),
  and waits for a shell with a new PID to answer. Tested against stub commands for both cases, and for real on
  that desktop: `install.sh monitor agents` replaced the day-old shell with a new one, which loaded both widgets
  with no QML errors.
- **Agents launch settings** (2026-11-28): the KDE stand-in `omarchy-agent` ran each CLI bare, so Codex opened in
  its default workspace-write sandbox with network off and couldn't clone or fetch (seen on the CachyOS desktop).
  It now launches every agent with the same flags as Omarchy's `omarchy-agent` at the vendored commit (Codex
  `--approve-for-me`, Claude `--permission-mode auto`, OpenCode `--auto`, ...), starts in `~/Work` from `$HOME`
  like Omarchy, and sets `CODEX_HOME`/`CLAUDE_CONFIG_DIR`/`GROK_HOME` for the selected account (before, a second
  account opened as the primary). Not ported: Omarchy's provider model pick (`--provider` opens plain
  `opencode --auto`), prompts and local models. Command lines checked against stubs; codex 0.172 accepts the
  flag. That wasn't enough: a session opened with `--approve-for-me` still ran curl in the sandbox, failed at DNS
  and asked for no escalation. So Codex also gets `-c sandbox_workspace_write.network_access=true` (an addition to
  Omarchy's settings, noted in the README). `codex sandbox` with workspace-write: curl fails DNS by default, gets
  HTTP 200 with the flag. Omarchy mode uses Omarchy's own launcher and doesn't get the flag.
  Also: before its first `state.sh` reading the popup asked for logos under `/usr/share/omarchy`, which logged
  "Cannot open" on machines without Omarchy and failed `check.sh agents`; it now asks for none until the reading
  names the assets folder. `check.sh agents monitor` ok on the CachyOS desktop (no Omarchy).
- **Release 2026.11.28 rebuilt** (2026-11-28): replaced the morning's prerelease with one at the Shrew 1.9.0 /
  Agents 1.2.1 commit. All six native packages were built on the CachyOS desktop (`makepkg`, plus Arch's `dpkg` and
  `rpm-tools`), so the Arch packages are `.pkg.tar.zst` and the RPMs carry no `.fc44` dist tag; the README links
  follow. Contents checked: root-owned files, Shrew 1.9.0, the Codex launch flag, no Omarchy Update in the native
  collection, no `STATE.md` in the bundle. The Arch-built `.deb` and `.rpm` haven't been installed on Debian or
  Fedora yet.
- **Tailscale 1.2.0** (2026-11-28): restyled like Power and Agents (`ui/Popup.qml`, which takes the widget as `w`
  so it can be rendered offscreen with sample data): a hero row (mark, this machine and IP, machines online),
  a 15-minute tunnel throughput graph from `tailscale0`'s byte counters (sampled with every reading, so it has
  history when opened), exit node and account as button-and-menu pickers (Plasma's ComboBox has a sizing
  binding loop in 6.8 that fails `check.sh`), machines with how each is reached (direct, peer relay, DERP relay
  with its region, idle, offline with last seen) and their traffic, and a details grid (tailnet, home relay,
  DNS name, version, IPv6, key expiry). Control needs root or Tailscale's operator role: `state.sh` reads
  `OperatorUser` from `tailscale debug prefs`; without it the popup is read-only (no switch, pickers as text,
  no middle-click or menu action) with the one command that enables it. jc tested disconnect as operator.
  Rendered offscreen connected, disconnected and read-only; `check.sh` ok.
- **Omarchy-only widgets** (2026-11-28): a widget whose `X-JC372-Requires` is an `omarchy-*` command (Omarchy
  Update) isn't offered by `install.sh` where that command is missing (not in the checklist or `--list`, skipped by
  `--all`, "is for Omarchy machines" when named), and `packaging/install-files.sh` leaves it out of native
  packages. Other missing requirements (Tailscale) still show as unavailable. Tested with a PATH without Omarchy
  (list, `--all`, named) and with it, and by staging both package scopes.

## Tested on

| Machine | Distro | Arch | Plasma | Omarchy | Shrew | Agents | Power | Tailscale | Update |
|---|---|---|---|---|---|---|---|---|---|
| ASUS Zenbook A16 (Snapdragon X2 Elite) | Omarchy + Plasma | aarch64 | 6.8.0 | yes (and forced KDE mode) | loads, data ok | loads, data ok | loads, data ok | loads, data ok | loads |
| Desktop (Intel Arrow Lake iGPU + NVIDIA GTX 1070) | CachyOS, KWin Wayland | x86_64 | 6.8.3 | no | installer bundle installs all four widgets and adds them to the tray. GPU page reads both adapters: i915 (clock, max clock) and NVIDIA GTX 1070 (load, clock 139 MHz of 1923 MHz, 30 °C, 12 W, 8 GB VRAM) via `sample.py --graphics` | installs, empty state renders (no accounts) | installs, stands down on a battery-less desktop | installs; `state.sh` reports Running, 4 peers, self `desktop` | n/a |
| Legion 82RG (Radeon 680M + NVIDIA RTX 3070 Ti) | CachyOS, KWin Wayland | x86_64 | 6.8.3 | no | native package (`pacman -U`) installs cleanly. GPU page reads both adapters: amdgpu 680M (load, 2200 MHz, 38 °C, 10.1 W) and RTX 3070 Ti (load, clock, 34 °C, 10.3 W, 8 GB VRAM) | installs | installs | installs | n/a |
| widgettest-fed (VM) | Fedora 44 KDE | x86_64 | 6.8.3 | no | native RPM installs to `/usr/share/plasma/plasmoids`, icon and desktop entry present | in package | in package | in package | n/a |
| widgettest-deb (VM) | Debian 13 KDE | x86_64 | 6.3.6 | no | native `.deb` installs with `apt`, four plasmoids in `/usr/share/plasma/plasmoids`; collector returns cores, processes, uptime and the virtio GPU | in package | in package | in package | n/a |
| Bazzite KDE test machine | Bazzite 45 (Kinoite) | x86_64 | 6.8.3 | no | Arch package metadata and files readable, pacman install unverified | | | | n/a |

On Bazzite 45 KDE, the Shrew `2026.11.28-1` Arch package metadata and file list were readable. The host had no `pacman` and no Arch test environment was available, so package installation remains unverified.

Quick Wheel 1.2.1 uses the shared pages from Agents 1.3.1 (merged with main's 1.2.1 launch fixes as 1.3.2 on 2026-11-30) and Power 1.3.0. Codex Bar is a separate GTK utility.

## In flight

- Nothing.

## Known problems

- Not yet clicked through: star, desktop app, make menu, use/rename/add account, sign in again, remove, and the add
  screen tiles. Only loading was verified.
- Visual layout has not been seen by an agent (no screenshots under KWin).
- Sign-in runs in Omarchy's terminal, not inline like Omarchy's panel: the executable engine can't write a pasted
  code or key to the running `omarchy-agent-account-add --events`. Doing it inline would need a small helper (e.g.
  a FIFO, or a Python bridge) to relay stdin.
- Not ported from Omarchy's panel: local and network models, drag-to-reorder, spend/balance charts, the rotating
  hero line, and pace ticks on the meters.
- The Add Widgets list shows a `{}` icon (`code-context`), because metadata can't use the Nerd Font glyph.
- power: the plug/unplug auto-switch hasn't been tested with a real cable. It polls `OnBattery` every 5 s, because
  `dbus-monitor` can't subscribe on the system bus as a normal user.
- power: switching profiles from the popup, the graph's look and the hour buttons haven't been tried.
- power: Plasma's own battery icon is still in the system tray. Both can be shown.
- shrew: on a machine with the `vkms` module loaded, `/sys/class/drm` exposes a virtual adapter that the GPU page
  lists as `faux_driver` next to the real GPUs. Filtering DRM devices without a PCI address would drop it.
- shrew: brightness/temperature for an Intel iGPU is thin on CachyOS (no `gpu_busy_percent`, no hwmon entry), so the
  iGPU card shows clock and max clock only while the NVIDIA card on the same box shows the full set.
- The Debian 13 test guest has no working GL: plasmashell runs, `kscreen-doctor` reports Output Virtual-1 enabled at
  1280x800, but `libEGL` cannot create a dri2 screen and both QEMU `screendump` and `ffmpeg -f kmsgrab` return black.
  Debian coverage is install + data only; capture the dashboard on real hardware.
- Verification of the tray popups themselves is blocked when the desktop session is locked: `plasmawindowed`
  renders, but its dashboard stays on "Connecting…" outside plasmashell, and KWin refuses screenshots of the panel.

## Next

- User click-through of every action, and fixes from it.
- Optionally an inline sign-in via a stdin relay.
- Later: install and run models from the widget (Omarchy's `omarchy-local-ai` catalog, GPU machines only), and pi
  as an alternative to opencode for local models.
- First public release: use `scripts/release.sh --native-dir DIR` to attach the individual widgets,
  the per-user installer and the Arch, Debian and Fedora packages for Shrew and the collection.
  See [the packaging reference](../packaging/README.md) for the KDE Store, AUR and binary repository routes.
  CachyOS testing was reported by jc. Its Plasma version and feature coverage are pending in the test log.

## GNOME port

- `gnome/install.sh` installs independent Agents, Power, Tailscale, Omarchy
  Update, and Shrew extensions for GNOME Shell 51. Each uses a copy of the
  existing backend. Shrew opens the shared Qt Quick dashboard in a standalone
  PySide6 application.
- Fedora 45 ARM64 / GNOME Shell 51.1 verified all five release ZIPs install
  with `gnome-extensions` and load in the Wayland session. Agents
  usage and Add, Power history, Tailscale peers, and the Omarchy Update list
  rendered against synthetic data. The VM verified the empty Agents backend,
  GNOME Console launching, and live Shrew preview and dashboard. Plasma
  `scripts/check.sh` passed for all five widgets.
- Open: full Agents account and local model actions, Power automatic profile
  switching, Tailscale Taildrop and peer actions, and settings parity. Real
  provider sign-in, tailnet changes, and running an Omarchy update were not
  exercised.
