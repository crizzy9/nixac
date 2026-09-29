# Multica agents on this Mac

How the Mosaic setup here serves Multica agent runs (MOSA-11). The agents' own
how-to is the `mosaic-dev-env` skill in the Multica workspace. This page is for
you, the operator.

## What an agent run gets

- **The daemon runs under launchd** (`launchd.agents.multica-daemon` in
  `agents.nix`), as `zsh -lc "exec multica daemon start --foreground"`. Every
  agent inherits a login shell's environment (the nix-darwin PATH, Home
  Manager's session vars) plus `MOSAIC_AGENT=1`, and none of your
  interactive-shell state.
- **Task worktrees get the envrc.** Multica creates them under
  `~/multica_workspaces/<workspace>/<task>/worktree`, which gets the same
  `.envrc` as `~/dev/mosaic` (`devDirs` in `home.nix`). So
  `cd <worktree> && direnv exec . <cmd>`, or simply `mosaic-run <cmd>`, gives
  an agent the devShell, `.env` and the registry credentials.
- **Credentials come from a file, never from `op`.** Under `MOSAIC_AGENT` the
  envrc doesn't call `op`, because every call would pop a Touch ID prompt on
  your screen. It loads `~/.config/mosaic-agents/registry.env` instead (0600).
  You write that file with `mosaic-agent-secrets refresh`. A variable the file
  lacks is logged, never asked for.
- **Git identity is automatic.** `~/multica_workspaces/` is a `git.work.dirs`
  entry, so every checkout there commits as `spadia <shyam@mosaicapp.com>` with
  the work SSH key. That includes `multica repo checkout` clones from Multica's
  own cache.

## Commands

| Command | Where | What |
|---|---|---|
| `mosaic-run [-C dir] <cmd>` | anywhere | Runs `<cmd>` from the worktree root inside its devShell (`direnv exec .` under a dev root, `nix print-dev-env` elsewhere). The banner goes to stderr. `--check` shows what it would use. |
| `services-private up \| run -- <cmd> \| down [--purge]` | in a devShell | This worktree's own postgres (and redis) on free ports, in `.data/private`. `run` applies the env (test DB URLs, `REDIS_PORT`, `PGHOST`/`PGPORT`) to `<cmd>`. For tests next to a running `services`. |
| `mosaic-agent-secrets refresh \| status \| clear` | your terminal | Writes the agents' credentials file from 1Password: `BUNDLE_ENTERPRISE__CONTRIBSYS__COM`, `NPM_TASKFORCESH_TOKEN`, `NPM_TOKEN`. Rerun it after a rotation. It refuses to run for agents or without a terminal. |

## The daemon

| Task | Command |
|---|---|
| Status | `multica daemon status` |
| Restart | `launchctl kickstart -k gui/$(id -u)/org.nix-community.home.multica-daemon` |
| Stop until next login | `launchctl bootout gui/$(id -u)/org.nix-community.home.multica-daemon` |
| Start again | `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/org.nix-community.home.multica-daemon.plist` |
| Update Multica | `brew upgrade multica`, then Restart |
| Logs | `multica daemon logs`, plus `~/Library/Logs/multica-daemon.launchd.log` for startup and crash output |

- **`multica daemon stop` and `multica daemon restart` don't do what they say here.** `stop` only triggers a launchd restart (KeepAlive). `restart` briefly starts a hand-started copy, which launchd's copy then races. Use the launchctl commands above.
- **Self-update is off under launchd** (`MULTICA_DAEMON_AUTO_UPDATE` and `..._AUTO_RELOAD`). A self-update spawns its successor in a new session that launchd can't supervise.
- **Handover from a hand-started daemon.** After the rebuild, the launchd copy fails every 30 s with "another daemon is already running" until the old one stops. Once no task is running, run `multica daemon stop`. launchd's copy takes over within 30 s.
