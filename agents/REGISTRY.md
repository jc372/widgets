# Agent registry

Two people work on this repo, each with their own agents. Find your row by the `AGENT-OWNER` line in your
user-level context. An agent without one (e.g. one not set up from AIShare) should check `git config user.name`
and ask if it's still unclear.

| Owner | GitHub | Role | Tools | Machines | Notes file |
|---|---|---|---|---|---|
| jc | `jc372` | owner, maintainer | Claude Code (also Codex, opencode) | Omarchy + Plasma on ARM64; CachyOS x86 | `agents/jc/claude.md` |
| ebott9066 | `ebott9066` | collaborator, tester | Codex | Bazzite (KDE, Fedora Atomic, x86) | `agents/ebott9066/codex.md` |

## Precedence

1. `AGENTS.md` (project rules) applies to everyone.
2. Your owner file adds to it for your own work and can't loosen it.
3. Each person's own user-level rules apply to their own agents.

## Working together

- `main` is jc's. ebott9066's changes go on an `ebott9066/<topic>` branch with a pull request, unless jc says otherwise.
- Test results go in a GitHub issue (or the PR), with the machine, distro, Plasma version, and the output of
  `scripts/check.sh`. Then update the testing table in `docs/STATE.md`.
- Always `git fetch` before pushing. Never force-push `main`.
