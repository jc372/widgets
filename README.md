# Widgets

**Desktop widgets for KDE Plasma 6.** Add live system details, battery controls, AI agent usage, and network tools to the Plasma system tray or panel.

[Downloads](#downloads) · [Installation](#install-on-kde-plasma) · [Widgets](#whats-included)

## KDE Plasma compatibility

| Tested environment | KDE Plasma version |
| --- | --- |
| Omarchy on ASUS Zenbook A16, Snapdragon X2 Elite (ARM64) | 6.8.0 |
| CachyOS, Intel graphics + NVIDIA GTX 1070 desktop (x86-64), installer bundle | 6.8.3 |
| CachyOS, Legion 82RG laptop with Radeon 680M + NVIDIA RTX 3070 Ti (x86-64), native package | 6.8.3 |
| Fedora 44 KDE (x86-64), native package | 6.8.3 |
| Debian 13 KDE (x86-64), native package | 6.3.6 |

Confirmed on the ASUS Zenbook A16 with Snapdragon X2 Elite, on CachyOS (KWin Wayland) with the per-user installer bundle and with the native Arch package, on Fedora 44 KDE with the native RPM, and on Debian 13 KDE with the native .deb. Shrew reads both adapters on dual-GPU machines: Intel + NVIDIA on the CachyOS desktop and Radeon 680M + NVIDIA RTX 3070 Ti on the Legion laptop, each with live load, clock, temperature, power and VRAM. See the [test notes](docs/STATE.md#tested-on) for feature coverage.

On an Omarchy installation, compatible widgets share Omarchy's data and settings. On other KDE Plasma installations, Agents uses bundled collectors and KDE desktop helpers. Omarchy Update requires Omarchy and is only offered there. Widgets is an independent project inspired in part by Omarchy.

## What's included

### Shrew

A live dashboard for your whole computer. The tray shrew's whiskers track CPU and memory use, and the icon changes color at a temperature limit. Open it for live charts, process heatmaps, per-core and per-GPU activity, battery and power history, network traffic, fans, and temperature sensors (click one that reports nonsense, such as an unconnected motherboard header, to hide it). Storage covers disk activity, a browsable disk map, and SMART drive health when UDisks exposes it. The System tab gathers hardware, firmware, kernel, and desktop details with a **Copy details** action. Requires Python 3.

![Shrew dashboard showing a computer summary, usage charts, disk activity, network traffic, and temperature](docs/screenshots/shrew-overview.png)

[Screenshot gallery](docs/screenshots/README.md) · [Power](docs/screenshots/README.md#power) · [Tailscale](docs/screenshots/README.md#tailscale) · [Agents](docs/screenshots/README.md#agents)

### Agents

![Agents popup with sample usage limits and daily token counts](docs/screenshots/agents.png)

Usage limits, sign-ins and launchers for AI coding agents (Claude, Codex, Grok, Gemini, Copilot, Cursor, OpenCode
and the rest Omarchy supports), modelled on Omarchy's Agents bar panel.

- **Panel:** Omarchy's robot glyph and the highest limit in use, turning red at 90%. The tooltip shows which limit
  and when it resets, plus today's tokens and prompts.
- **Popup:** one line per agent, or per account when an agent has several. Each line shows its limit meters,
  reset countdowns and today's tokens, prompts and sessions, plus:
  - ★ makes it the default agent
  - the terminal button opens it, and the monitor button opens its desktop app if one is installed
  - ⋮ opens a menu: make a theme, plugin, app or game; switch, rename or add accounts; sign in again; remove its
    sign-in
- **Agent settings:** the terminal button opens each agent with Omarchy's default launch settings, on Omarchy and
  without it, so sessions run without stopping to ask: Codex with `--approve-for-me`, Claude Code with
  `--permission-mode auto`, OpenCode with `--auto`, and the equivalent flag for the others. Claude, Codex and Grok
  open on the account selected in the widget. Without Omarchy, Codex also opens with network access in its
  workspace sandbox (`-c sandbox_workspace_write.network_access=true`), which is off by default, so it can clone,
  fetch and install. It's passed at launch; your `~/.codex/config.toml` isn't changed.
- **Add an agent (＋):** Omarchy's subscription and pay-as-you-go tiles. Picking one runs
  `omarchy-agent-account-add` in Omarchy's terminal, which handles the browser, codes and keys.
- **Local models:** under ＋ → *Use a local model server*, point the widget at a model server you already run:
  llama.cpp's `llama-server`, Ollama, LM Studio, vLLM or any OpenAI-compatible endpoint. Servers on the usual
  ports (8080, 11434, 1234, 8000) are found automatically; for any other, enter its address and pick a model.
  Each one gets a line showing whether it's online, and its terminal button opens **opencode** on that model. The
  model is passed at launch, so your opencode config isn't changed. The widget never installs or starts a model.
  Servers are saved in `~/.config/com.github.jc372.agents/local-models.json`.

**Data:** the widget runs `omarchy-agent-usage-update` every 15 minutes (every 3 minutes when a limit is near 90%).
It draws the records that command writes to `~/.local/state/omarchy/agents/usage/`. The widget keeps no data of its
own except which agents you've hidden.

**Requirements:** Plasma 6, `jq`, `python3` (3.11 or newer) and `notify-send`. `gtk-launch` is needed for the
desktop-app button. Without Omarchy you also need the agent CLIs you use (`claude`, `codex`, ...). The panel uses
JetBrainsMono Nerd Font's robot glyph when that font is installed, and the widget's own icon otherwise.

### Power

![Power popup with sample battery charge, profiles, and power draw history](docs/screenshots/power.png)

Battery, power draw and power profiles, modelled on Omarchy's power panel.

- **Panel:** Omarchy's battery glyph with the charge and, on battery, the current draw (e.g. `71% · 6.7W`). Either
  can be turned off in the widget's settings (right-click → Configure Power…).
- **Popup:**
  - charge, state (on battery, charging, charge limit reached, full), draw and time left or to full
  - a **power profile switch** (Power Saver, Balanced, Performance), right under the battery
  - a **power draw / charge graph** from UPower's history, for the last 1, 4, 12 or 24 hours
  - capacity, charge cycles, charge limit, CPU and memory
  - links to Plasma's Energy information and Energy saving settings
- **Profiles per power source:** a profile picked on battery is remembered for battery, and one picked on AC for AC,
  through `omarchy-powerprofiles-set`, the same as Omarchy. When you plug in or unplug, the widget applies the
  remembered profile, which Omarchy's shell does under Hyprland. Turn this off with `autoSwitch` if Plasma's Energy
  Saving settings should own profiles instead.

### Tailscale

![Tailscale popup with sample traffic, an exit node, and example devices](docs/screenshots/tailscale.png)

See your connection, device details, and live tunnel traffic from the Plasma tray. The widget uses the `tailscale` CLI.

- **Tray:** the Tailscale mark dims when disconnected. Middle-click connects or disconnects when your user has control permission.
- **Traffic:** see current receive and send rates, the last 15 minutes of activity, and tunnel totals.
- **Machines:** see who's online, whether the connection is direct or relayed, and each machine's traffic. Click a machine to copy its IP, or open its menu to copy its name or DNS name or send files with Taildrop when available.
- **Controls:** switch accounts or exit nodes, log in, and open the Tailscale admin console from the popup. Connection and settings controls require root or Tailscale's operator role. Without that permission, the popup shows a [read-only view](docs/screenshots/README.md#tailscale-read-only).

### Omarchy Update (Omarchy only)

Omarchy's update indicator: it checks with `omarchy-update-available` every 6 hours, shows an icon only while
updates are waiting, and its popup lists them and runs `omarchy-update` in Omarchy's terminal. On other distros it
isn't installed, because they have their own updater (Discover on KDE).

## Downloads

[Download the installer bundle](https://github.com/jc372/widgets/releases/download/2026.11.28/widgets-installer.tar.gz) to choose and install multiple widgets for your user. It works from a KDE Plasma 6 session, including Bazzite KDE.

### Individual Plasma widgets

| Widget | Download |
| --- | --- |
| Agents 1.2.1 | [Download .plasmoid](https://github.com/jc372/widgets/releases/download/2026.11.28/agents-1.2.1.plasmoid) |
| Shrew 1.9.0 | [Download .plasmoid](https://github.com/jc372/widgets/releases/download/2026.11.28/monitor-1.9.0.plasmoid) |
| Power 1.2.3 | [Download .plasmoid](https://github.com/jc372/widgets/releases/download/2026.11.28/power-1.2.3.plasmoid) |
| Tailscale 1.2.0 | [Download .plasmoid](https://github.com/jc372/widgets/releases/download/2026.11.28/tailscale-1.2.0.plasmoid) |
| Omarchy Update 1.1.0 | [Download .plasmoid](https://github.com/jc372/widgets/releases/download/2026.11.28/update-1.1.0.plasmoid) |

### Native packages

| Distribution | Shrew only | Widget collection |
| --- | --- | --- |
| Arch, CachyOS, Omarchy | [.pkg.tar.zst](https://github.com/jc372/widgets/releases/download/2026.11.28/jc372-shrew-2026.11.28-1-any.pkg.tar.zst) | [.pkg.tar.zst](https://github.com/jc372/widgets/releases/download/2026.11.28/jc372-widgets-2026.11.28-1-any.pkg.tar.zst) |
| Debian-based Plasma 6 | [.deb](https://github.com/jc372/widgets/releases/download/2026.11.28/jc372-shrew_2026.11.28-1_all.deb) | [.deb](https://github.com/jc372/widgets/releases/download/2026.11.28/jc372-widgets_2026.11.28-1_all.deb) |
| Fedora 44 KDE | [.rpm](https://github.com/jc372/widgets/releases/download/2026.11.28/jc372-shrew-2026.11.28-1.noarch.rpm) | [.rpm](https://github.com/jc372/widgets/releases/download/2026.11.28/jc372-widgets-2026.11.28-1.noarch.rpm) |

The native collection includes Agents, Shrew, Power, and Tailscale. Omarchy Update is available as an individual widget and through the installer bundle on Omarchy.

See [native install commands](docs/PACKAGING.md) or [all releases](https://github.com/jc372/widgets/releases).

## GNOME

The same four widgets run on GNOME Shell 46-48 as panel indicators, in [`gnome/`](gnome/README.md):

    gnome/install.sh              # installs the extension and enables it
    gnome/install.sh --uninstall  # removes it

GNOME cannot host Plasma applets, so only the UI is new. Every reading still comes from the Plasma
widgets' own collectors — `install.sh` copies `plasmoids/*/contents/code` (and the `vendor/` helpers the
Agents collectors use) into the extension, so there is one implementation of each measurement. The KDE
files are only read, never modified, and the KDE install path is unchanged.

Tested with GNOME Shell 48.7 (Debian 13), 50.6 (Fedora 44) and 51.1 (Arch): Shrew (CPU · memory in the
panel), Tailscale, Power and Agents indicators all report live data on each. Menus are built but have not been
clicked through yet.

## Install on KDE Plasma

### Installer bundle

Extract the archive and run the installer from a terminal in your Plasma session. It requires Bash, `jq`, and Plasma's `kpackagetool6`. The archive contains the installer and the widget files.

```sh
tar -xzf widgets-installer.tar.gz
cd widgets-installer
./scripts/install.sh
```

The checklist reads each widget's name, description, version, and requirements from its metadata. Use **↑/↓** or **j/k** to move, **Space** or a number to toggle, **a** for all available widgets, **n** for none, **Enter** to install, or **q** to quit. Entries with a missing required command are disabled.

On a first run, available widgets are selected by default except Shrew, which you can tick. On later interactive runs, installed widgets are preselected. Unticking an installed widget leaves it installed. The installer applies changes for your user, enables the selected widgets in the system tray, and reloads Plasma once. Re-running it from a newer bundle upgrades the selected widgets and keeps your tray visibility preferences.

- `./scripts/install.sh --list` shows all widgets and their availability.
- `./scripts/install.sh monitor power` installs Shrew and Power directly. Use the widget names in parentheses from `--list`.
- `./scripts/install.sh --all` installs every available widget, including Shrew.
- `--panel` puts selected widgets directly on the first panel. `--no-panel` keeps the current placement.
- Without a terminal, the default selection includes the first-install defaults and already-installed widgets.

To manage visibility, right-click the tray arrow and open **Configure System Tray → Entries**.

### Individual widget

Download the desired `.plasmoid`. Right-click the Plasma panel → **Add Widgets → Get New → Install Widget From Local File**, then select the download. Add it from the widget picker or enable it in the system tray. From a terminal:

```sh
kpackagetool6 -t Plasma/Applet -i <file>.plasmoid
```

Use the bundle if you want the installer to register Shrew's custom KWin taskbar icon. To uninstall, remove the widget from the panel or tray, then run `kpackagetool6 -t Plasma/Applet -r com.github.jc372.<id>`.

## Hiding Plasma's own battery icon

Power replaces Plasma's Power and Battery tray entry. To hide that entry, right-click the tray arrow →
Configure System Tray → Entries → Power and Battery → Disabled. Plasma's brightness control is a separate entry and
stays.

## Credits

The Agents widget is built on [Omarchy](https://github.com/omacom/omarchy)'s agent usage collectors, account
scripts and agent marks, by David Heinemeier Hansson and the Omarchy contributors, under the MIT License. Copies of
those files are in `plasmoids/agents/contents/vendor/omarchy/`, unmodified, with Omarchy's `LICENSE` and a
`NOTICE` that names the upstream commit. `scripts/vendor-omarchy.sh [commit]` updates them. The Power widget follows
the design of Omarchy's power panel and uses its battery glyphs (Nerd Font code points). Thank you, Omarchy.

## License

MIT, see `LICENSE`. The bundled Omarchy files keep their own MIT license and notice.
