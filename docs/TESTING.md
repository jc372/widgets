# Manual test checklist

Run `scripts/install.sh`, restart plasmashell (`systemctl --user restart plasma-plasmashell.service`), add both
widgets to a panel, and run `scripts/check.sh`. Then work down this list and report what fails, with screenshots,
in an issue or PR. Note the machine, distro, Plasma version (`plasmashell --version`), and whether Omarchy is
installed.

## Agents

- [ ] The panel shows the robot (glyph, or the widget's icon without the Nerd Font) and a percentage once an agent
      is signed in.
- [ ] Without Omarchy: `~/.local/state/omarchy/agents/usage/*.json` appears within a minute of adding the widget.
- [ ] ＋ → pick Claude (or Codex): a terminal runs the sign-in. Afterwards the agent's line appears with limits.
- [ ] The terminal button opens the agent's CLI in your terminal.
- [ ] ★ makes it the default. The header's >_ then opens it.
- [ ] ⋮ → Sign in again; Rename account (only with two accounts); Remove sign-in… asks first, then removes it.
- [ ] A second account: ⋮ → Add another account…, name it, sign in. Two lines appear and Use this account switches.
- [ ] Without Omarchy, the ⋮ menu has no "Make a theme/plugin/app/game" items.

## Power

- [ ] The panel shows the battery and, on battery, the draw (e.g. `71% · 6.7W`).
- [ ] The popup shows charge, state, draw, time left, capacity, cycles, charge limit (if supported), CPU and memory.
- [ ] Power draw / Charge graph, with the 1h/4h/12h/24h buttons.
- [ ] Profile buttons switch the profile (`powerprofilesctl get` agrees).
- [ ] Set Power Saver on battery and Performance on AC, then unplug and plug in: within about 5 s the profile follows.
- [ ] Right-click → Configure Power… shows the settings page, and the toggles take effect.
- [ ] Bazzite (tuned-ppd): `powerprofilesctl list` works and the profiles shown match it.
