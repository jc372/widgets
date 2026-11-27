# Omarchy Plasma widgets

KDE Plasma 6 widgets for running Plasma alongside [Omarchy](https://omarchy.org) on the same machine. They bring
Omarchy desktop features into Plasma by calling Omarchy's own scripts, so both desktops show the same data and
change the same settings.

This is an unofficial community project. It is not made or endorsed by the Omarchy project. The widgets need an
Omarchy install: the scripts they call (`omarchy-agent*`, `omarchy-default-agent`, `omarchy-launch-*`) and the
agent marks under `/usr/share/omarchy/` come from it.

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

**Data:** the widget runs `omarchy-agent-usage-update` every 15 minutes (every 3 minutes when a limit is near 90%).
It draws the records that command writes to `~/.local/state/omarchy/agents/usage/`. The widget keeps no data of its
own except which agents you've hidden.

**Requirements:** Plasma 6, Omarchy, `jq`, a Nerd Font for the panel glyph (Omarchy ships JetBrainsMono Nerd Font)
and `gtk-launch` for desktop apps.

## Install

From a release: download `agents-<version>.plasmoid`, then run

    kpackagetool6 -t Plasma/Applet -i agents-<version>.plasmoid

Or right-click the panel → Add Widgets… → Get New → Install Widget From Local File.

From source:

    scripts/install.sh            # install or upgrade every widget
    systemctl --user restart plasma-plasmashell.service

Then add the widget: right-click the panel → Add Widgets… → search for its name.

To remove it: `kpackagetool6 -t Plasma/Applet -r com.github.jc372.agents`

## Development

    scripts/install.sh --link     # symlink the repo into Plasma, so edits go live after a shell restart
    scripts/check.sh              # each widget loads without QML errors (needs a Plasma session)
    scripts/package.sh            # dist/<widget>-<version>.plasmoid for a release

## License

MIT, see `LICENSE`. The agent marks are drawn from the user's Omarchy install at runtime and are not
redistributed here.
