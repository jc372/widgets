# Manual test checklist

Run `scripts/install.sh` (it reloads Plasma and puts both widgets on your panel), then `scripts/check.sh`.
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
- [ ] The popup shows charge, state, draw, time left, capacity, cycles, charge limit (if supported), CPU and memory.
- [ ] Power draw / Charge graph, with the 1h/4h/12h/24h buttons.
- [ ] Profile buttons switch the profile (`powerprofilesctl get` agrees).
- [ ] Set Power Saver on battery and Performance on AC, then unplug and plug in: within about 5 s the profile follows.
- [ ] Right-click → Configure Power… shows the settings page, and the toggles take effect.
- [ ] Bazzite (tuned-ppd): `powerprofilesctl list` works and the profiles shown match it.
