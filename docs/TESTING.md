# Manual test checklist

Run `scripts/install.sh` (it enables the widgets in the system tray and reloads Plasma once), then
`scripts/check.sh`.

## Tray

- [ ] The widgets appear in the system tray (some may be in the ▲ hidden area).
- [ ] Configure System Tray → Entries lists Agents, Power, Tailscale (and Omarchy Update on Omarchy). Set one to
      Disabled, re-run `scripts/install.sh`: it says "left disabled" and the entry stays off.
- [ ] Each widget's Configure… page opens and its settings stick.
- [ ] `scripts/install.sh` shows the checklist; untick one, press enter: only the ticked ones install. Omarchy
      Update shows "not available" without Omarchy.
- [ ] Running `scripts/install.sh --all` several times in a row never leaves you without a panel.
If something doesn't show up or work, run `scripts/doctor.sh > doctor.txt` and attach `doctor.txt` to the issue.
It masks email addresses and prints no usage records. Then work down this list and report what fails, with screenshots,
in an issue or PR. Note the machine, distro, Plasma version (`plasmashell --version`), and whether Omarchy is
installed.

## Agents

- [ ] The panel shows the robot (glyph, or the widget's icon without the Nerd Font) and a percentage once an agent
      is signed in.
- [ ] Without Omarchy: `~/.local/state/omarchy/agents/usage/*.json` appears within a minute of adding the widget.
- [ ] ＋ → pick Claude (or Codex): a terminal runs the sign-in. If the agent's CLI isn't installed and there's no
      `mise`, the terminal offers to install mise for your user (`~/.local/bin`). Answer y; it then installs the
      CLI with mise and signs in. Afterwards the agent's line appears with limits.
- [ ] The terminal button opens the agent's CLI in your terminal.
- [ ] ★ makes it the default. The header's >_ then opens it.
- [ ] ⋮ → Sign in again; Rename account (only with two accounts); Remove sign-in… asks first, then removes it.
- [ ] A second account: ⋮ → Add another account…, name it, sign in. Two lines appear and Use this account switches.
- [ ] Without Omarchy, the ⋮ menu has no "Make a theme/plugin/app/game" items.
- [ ] Local model: start a server (e.g. `llama-server -m model.gguf --port 8080`, or Ollama). Under ＋ it's listed
      under "Use a local model server"; click it. The line says Online, and its terminal button opens opencode on
      that model (needs opencode installed). Stop the server: within a minute the line says Offline.
- [ ] Other server: enter an address that isn't on a usual port, Check, then Add a model.

## Power

- [ ] The panel shows the battery and, on battery, the draw (e.g. `71% · 6.7W`).
- [ ] Plug in: within about 5 s the icon turns green and shows charging, also at a charge limit (the tooltip then says
      "Plugged in · charge limit reached"). Unplug: back to the plain battery.
- [ ] The popup shows charge, state, draw, time left, capacity, cycles, charge limit (if supported), CPU and memory.
- [ ] Power draw / Charge graph, with the 1h/4h/12h/24h buttons.
- [ ] Profile buttons switch the profile (`powerprofilesctl get` agrees).
- [ ] Set Power Saver on battery and Performance on AC, then unplug and plug in: within about 5 s the profile follows.
- [ ] Right-click → Configure Power… shows the settings page, and the toggles take effect.
- [ ] Bazzite (tuned-ppd): `powerprofilesctl list` works and the profiles shown match it.

## Tailscale

- [ ] The panel mark is bright when connected and dimmed when disconnected. Middle-click toggles the connection.
- [ ] The popup lists this machine, your online machines, and exit nodes if any machine offers one.
- [ ] Clicking a machine copies its IP (paste it somewhere). ⋮ → Copy name / Copy DNS name work.
- [ ] ⋮ → Send files… opens a file picker; the file arrives on the other machine (`tailscale file get` there).
- [ ] Exit node: pick one, check `tailscale status` shows it, then pick None.
- [ ] If you haven't set the operator role: the first change shows "Changing Tailscale needs permission"; Allow asks
      for your password, and changes work afterwards.

## Omarchy Update (Omarchy machines only)

- [ ] Without Omarchy, `scripts/install.sh` prints "skipped com.github.jc372.update".
- [ ] With Omarchy and no updates, the widget takes no space (it shows in the panel's Edit Mode).
- [ ] When an update is waiting, the icon appears; its popup lists the update and "Update Omarchy" runs it in a
      terminal. After the terminal closes, the icon goes away.
