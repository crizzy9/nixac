# Multica agents on this Mac

How the Mosaic setup here serves Multica agent runs (MOSA-11, MOSA-16). The
agents' own how-to is the `mosaic-dev-env` skill in the Multica workspace. This
page is for you, the operator.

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
- **One Claude login, rotated by cswap.** Agents run plain `claude` on the
  login in `~/.claude`, and claude-swap switches which of your three accounts
  that is. See [Claude accounts](#claude-accounts-cswap).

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

## Claude accounts (cswap)

[claude-swap](https://github.com/realiti4/claude-swap) (`cswap`) keeps one Claude Code login (`~/.claude`, `~/.claude.json` and the `Claude Code-credentials` Keychain item) and swaps which account is in it. `cswap auto` runs under launchd (`launchd.agents.cswap-auto` in `agents.nix`) and switches before the active account reaches 90% of its 5-hour or 7-day window, to the account with the most quota left. Running agents keep working and pick up the new account within about 30 s.

Because there is one `~/.claude`, settings, skills, plugins and user-scope MCP servers are the same on every account. Only claude.ai connectors differ, because they live on Anthropic's side. This replaces MOSA-1's `claude-auto`, which kept one config dir per account. `claude-auto`, `claude-1`, `claude-2` and `~/.claude-1`, `~/.claude-2` stay as a rollback until they're retired.

| Task | Command |
|---|---|
| Accounts, usage and reset times | `cswap list` (`--json` for scripts), or `cswap` for the dashboard |
| Active account | `cswap status` |
| Switch now | `cswap switch` (next), `cswap switch 2`, or `cswap switch --strategy best` |
| Hold an account out of rotation | `cswap disable 2`, and `cswap enable 2` to return it |
| Settings | `cswap config` (`autoswitch.threshold`, `.strategy`, `.model`, …), then Restart |
| Restart the auto-switcher | `launchctl kickstart -k gui/$(id -u)/org.nix-community.home.cswap-auto` |
| Stop it until next login | `launchctl bootout gui/$(id -u)/org.nix-community.home.cswap-auto` |
| What it switched, and why | `jq -c 'select(.event == "switch")' ~/Library/Logs/cswap-auto.log` |
| Upgrade | `cswap upgrade` (runs `uv tool upgrade claude-swap`), then Restart |

### Adding the accounts (once, or on a new Mac)

1. New Mac only: `uv tool install --python 3.12 'claude-swap>=0.26.0'`, which puts `cswap` in `~/.local/bin`.
2. With `claude` logged into your first account: `cswap add --alias main`.
3. For each other account: start `claude`, run `/login` with that account, quit, then `cswap add`.
4. `cswap list` shows every account with its usage.

- **Never `/logout`.** Claude Code may revoke the refresh token of the account you're leaving, which is the copy cswap keeps. `/login` over the top is fine.
- **An account whose token died** shows as quarantined in `cswap list`. Log into it with `/login`, then run `cswap add --slot N`.
- **Not `cswap run` for agents.** Session mode gives one terminal its own account and config dir, and running an account both there and as the default login can leave one copy's token stale.
