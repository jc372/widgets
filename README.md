# Omarchy Plasma widgets

KDE Plasma 6 widgets for running Plasma alongside [Omarchy](https://omarchy.org) on the same machine. They bring
Omarchy desktop features into Plasma by calling Omarchy's own scripts, so both desktops show the same data and
change the same settings.

They work on any KDE Plasma 6 machine, x86 or ARM: Arch, CachyOS, Fedora/Bazzite and so on.

- **With Omarchy installed**, they use the machine's own Omarchy scripts, so Omarchy and Plasma share one set of
  data and settings.
- **Without Omarchy** ("KDE mode"), Agents runs a bundled copy of Omarchy's agent usage and account scripts, with
  small KDE replacements for Omarchy's desktop helpers. Power reads `upower`, `powerprofilesctl` and `/proc`
  directly. Omarchy-only extras, such as making Omarchy themes and plugins, are hidden.

This is an unofficial community project. It is not made or endorsed by the Omarchy project.

## Widgets

### Agents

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

Modelled on Omarchy's Tailscale panel, using only the `tailscale` CLI, so it works on any distro.

- **Panel:** the Tailscale dot mark, dimmed when disconnected, amber when it needs a login. Middle-click connects or
  disconnects, as does right-click → Connect/Disconnect.
- **Popup:**
  - a connect switch
  - this machine and its IP
  - the account picker, when there's more than one account
  - the exit node (none, or any machine that offers one)
  - your machines, online first ("Show offline" lists the rest). Click one to copy its IP; its ⋮ menu copies the
    name or DNS name, or **sends files with Taildrop**.
- **Log in:** when Tailscale needs a login, a button opens the login page in your browser.
- **Permission:** changing Tailscale needs root or Tailscale's "operator" role. If it's missing, the popup offers to
  grant it to your user (`pkexec tailscale set --operator=$USER`, which asks for your password once).
- Receiving Taildrop files isn't covered; use `tailscale file get`.

### Omarchy Update (Omarchy only)

Omarchy's update indicator: it checks with `omarchy-update-available` every 6 hours, shows an icon only while
updates are waiting, and its popup lists them and runs `omarchy-update` in Omarchy's terminal. On other distros it
isn't installed, because they have their own updater (Discover on KDE).

## Install

**Pick and install from the repo** (also how you upgrade: pull and run it again):

    git clone https://github.com/jc372/omarchy-plasma-widgets
    cd omarchy-plasma-widgets
    scripts/install.sh

It shows a checklist of the widgets, with what each one does and whether it's installed or has an update:

    › [x] 1. Agents  new · 1.2.0
           AI coding agent usage limits, sign-ins and local model servers ...
      [x] 2. Power  installed 1.2.2 → 1.2.3
      [ ] 3. Tailscale  new · 1.1.0
      [-] 4. Omarchy Update  not available: needs omarchy-update-available

↑/↓ (or j/k) move, space or the number toggles, `a` ticks all, `n` none, enter installs, q quits. On a first
install everything this machine can run is ticked, except new widgets marked "off by default" (Shrew, the system monitor);
after that, what you already have is. Installed widgets you
untick are left as they are. A widget whose requirement is missing can't be ticked: Omarchy Update needs Omarchy,
and Tailscale needs `tailscale`.

Without asking: `scripts/install.sh --all` (everything, including the off-by-default ones), or name or number them
(`scripts/install.sh power 3`). `scripts/install.sh --list` prints the numbered list. Run from a script or pipe, it
installs the first-install defaults plus anything already installed.

The installer installs for your user, enables the widgets in the **system tray**, and reloads Plasma once. In the
tray they behave like Plasma's own entries: right-click the tray arrow → **Configure System Tray → Entries** to set
each one to *Always shown*, *Shown when relevant*, *Always hidden* or *Disabled*. Re-running the installer keeps
those choices, including a widget you disabled. Each widget also has its own settings: right-click it → Configure…
In the tray, Omarchy Update stays out of sight until an update is waiting (with *Shown when relevant*, the default).

`--panel` puts them directly on the panel instead of the tray; `--no-panel` installs without placing them.

**Download just one:** each release on the Releases page has one `<widget>-<version>.plasmoid` per widget, and its
notes say what each does. Download the ones you want, then right-click the panel →
Add Widgets… → Get New → Install Widget From Local File, or run
`kpackagetool6 -t Plasma/Applet -i <file>.plasmoid`.

**To remove one:** right-click it → Remove, then `kpackagetool6 -t Plasma/Applet -r com.github.jc372.<widget>`.

## Development

    scripts/install.sh --link     # symlink the repo into Plasma, so edits go live after a shell restart
    scripts/check.sh              # each widget loads without QML errors (needs a Plasma session)
    scripts/doctor.sh             # a diagnostics report to attach to an issue
    scripts/package.sh            # dist/<widget>-<version>.plasmoid for a release
    scripts/release.sh            # a GitHub pre-release (tag YYYY.MM.DD) with every widget's .plasmoid
    scripts/vendor-omarchy.sh     # refresh the bundled Omarchy agent scripts (pinned commit)
    AGENTS_MODE=kde ...           # force KDE mode on an Omarchy machine, for testing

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
