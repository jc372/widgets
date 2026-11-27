# Ethan — Codex

- Main job: test the widgets on Bazzite (no Omarchy), where the Agents widget runs its bundled Omarchy scripts
  ("kde" mode) and Power uses upower and powerprofilesctl.
- Bazzite is Fedora Atomic: `/usr` is read-only, so widgets install per user in `~/.local/share/plasma/plasmoids`.
  Never `rpm-ostree install` anything for this project without Ethan's OK.
- Steps: `scripts/install.sh` (installs, reloads Plasma, adds both widgets to the panel), `scripts/check.sh`, then
  the checklist in `docs/TESTING.md`.
- Push fixes to an `ethan/<topic>` branch and open a PR.
