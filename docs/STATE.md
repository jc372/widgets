# State

As of: 2026-11-27

## Working

- **agents 1.0.0** loads in plasmawindowed and in the panel with no QML errors (Plasma 6.8.0, Omarchy, aarch64).
  - Shows usage meters and reset countdowns from Omarchy's records, with today's tokens, prompts and sessions.
  - The panel shows the robot glyph and the highest limit percentage.
  - `state.sh` returns records, the default agent, the add-check and desktop apps in about 0.2 s.
  - `omarchy-launch-tui` and `omarchy-launch-floating-terminal-with-presentation` work under KWin, not only Hyprland.
  - Two-level quoting of account names was tested with an apostrophe (`Jo's Work`).
  - The terminal button opening Codex was confirmed by the user.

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

## Next

- User click-through of every action, and fixes from it.
- Optionally an inline sign-in via a stdin relay.
- First public release: make the repo public, attach `dist/agents-1.0.0.plasmoid` to a GitHub release, optionally
  upload to store.kde.org.
