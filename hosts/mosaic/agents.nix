# Multica agents on this Mac (MOSA-11). Imported by ./home.nix.
#
#   mosaic-run             run a command in a Mosaic worktree's devShell from
#                          anywhere, banner on stderr (./bin/mosaic-run)
#   mosaic-agent-secrets   write the agents' private-registry credentials to a
#                          0600 file, from 1Password, in YOUR terminal
#                          (./bin/mosaic-agent-secrets)
#   multica-daemon         the Multica daemon as a launchd agent instead of a
#                          process started by hand from some shell
#   uv, cswap-auto         claude-swap (`cswap`, a uv tool) rotates the one
#                          Claude Code login between Shyam's three accounts,
#                          with `cswap auto` as a launchd agent (MOSA-16)
#
# ./multica-agents.md is the operator's guide: what agents get, how to restart
# or update the daemon, how to rotate the credentials, how the Claude accounts
# rotate.
{
  pkgs,
  host,
  ...
}:
let
  home = host.homeDirectory;

  mosaic-run = pkgs.writeShellApplication {
    name = "mosaic-run";
    # nix itself comes from PATH (the system profile), like in any shell.
    runtimeInputs = with pkgs; [
      git
      direnv
      coreutils
    ];
    text = builtins.readFile ./bin/mosaic-run;
  };

  mosaic-agent-secrets = pkgs.writeShellApplication {
    name = "mosaic-agent-secrets";
    runtimeInputs = with pkgs; [
      _1password-cli
      coreutils
    ];
    text = builtins.readFile ./bin/mosaic-agent-secrets;
  };
in
{
  home.packages = [
    mosaic-run
    mosaic-agent-secrets
    # Installs and upgrades claude-swap (cswap-auto below). nixpkgs doesn't
    # package it, and it needs Python 3.12+, which uv provides for the tool's
    # own venv. `cswap upgrade` runs `uv tool upgrade claude-swap`.
    pkgs.uv
  ];

  # The daemon used to be started by hand (`multica daemon start`) and so
  # inherited whatever shell started it: tmux, atuin and starship state, and —
  # started from inside a Mosaic worktree — that repo's devShell, RAILS_ENV and
  # 1Password tokens, handed to every agent. Under launchd it starts at login,
  # restarts if it dies, and gets exactly a login shell's environment.
  #
  #   zsh -lc        /etc/zshenv + Home Manager's session vars, no .zshrc: the
  #                  full nix-darwin PATH and nothing interactive.
  #   MOSAIC_AGENT   tells the Mosaic envrc (and mosaic-run) that this is an
  #                  agent: never call op, read the credentials file instead.
  #   AUTO_UPDATE / AUTO_RELOAD off
  #                  a self-update spawns the new daemon in a new session and
  #                  exits, which launchd can't follow: the successor would run
  #                  unsupervised while launchd kept failing to start another.
  #                  Update with `brew upgrade multica`, then kickstart (below).
  #
  # Restart:  launchctl kickstart -k gui/$(id -u)/org.nix-community.home.multica-daemon
  # Stop:     launchctl bootout gui/$(id -u)/org.nix-community.home.multica-daemon
  #           (`multica daemon stop` only restarts it: KeepAlive).
  # Logs:     ~/Library/Logs/multica-daemon.launchd.log (startup / crash output);
  #           the daemon's own log stays where `multica daemon logs` reads it.
  #
  # While a hand-started daemon is still running, this one exits at once with
  # "another daemon is already running" (it checks the health port before it
  # registers anything) and launchd retries every ThrottleInterval, so the
  # handover is: rebuild, then `multica daemon stop` the old one when idle.
  launchd.agents.multica-daemon = {
    enable = true;
    config = {
      ProgramArguments = [
        "/bin/zsh"
        "-lc"
        "exec /opt/homebrew/bin/multica daemon start --foreground"
      ];
      EnvironmentVariables = {
        MOSAIC_AGENT = "1";
        MULTICA_DAEMON_AUTO_UPDATE = "false";
        MULTICA_DAEMON_AUTO_RELOAD = "false";
      };
      WorkingDirectory = home;
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      StandardOutPath = "${home}/Library/Logs/multica-daemon.launchd.log";
      StandardErrorPath = "${home}/Library/Logs/multica-daemon.launchd.log";
    };
  };

  # claude-swap keeps ONE Claude Code login (~/.claude, ~/.claude.json and the
  # "Claude Code-credentials" Keychain item) and swaps which account is in it,
  # so settings, skills, plugins and user-scope MCP servers are the same on
  # every account and agents just run plain `claude`. It replaces MOSA-1's
  # claude-auto, which kept one config dir per account. cswap itself is a uv
  # tool, not a nix package (`uv tool install claude-swap` → ~/.local/bin/cswap,
  # so `cswap upgrade` works); the accounts are added once by hand with
  # `cswap add` (./multica-agents.md).
  #
  # `cswap auto` polls each account's 5-hour and 7-day usage about once a
  # minute and switches before the active one reaches the threshold (default
  # 90%, strategy `best`: the account with the most quota left). It switches
  # under Claude Code's own credential locks, so running agents keep working
  # and pick up the new account within ~30 s (Claude Code's Keychain cache).
  # Until the live login is an account cswap manages, it only logs that and
  # never touches it.
  #
  #   zsh -lc        the same login-shell environment as the daemon; finds
  #                  ~/.local/bin/cswap.
  #   --json         one event per line with a full timestamp (the human
  #                  output has no date). Under 1 MB a day; launchd appends,
  #                  so `: > <log>` empties it safely while it runs.
  #   no other flags settings come from `cswap config` (settings.json in
  #                  ~/.claude-swap-backup), read once at start: change them
  #                  there, then restart. Flags would silently override them.
  #
  # Restart:  launchctl kickstart -k gui/$(id -u)/org.nix-community.home.cswap-auto
  #           (also after `cswap upgrade` or `cswap config set`)
  # Stop:     launchctl bootout gui/$(id -u)/org.nix-community.home.cswap-auto
  # Logs:     ~/Library/Logs/cswap-auto.log
  launchd.agents.cswap-auto = {
    enable = true;
    config = {
      ProgramArguments = [
        "/bin/zsh"
        "-lc"
        "exec cswap auto --json"
      ];
      WorkingDirectory = home;
      RunAtLoad = true;
      KeepAlive = true;
      # Not installed yet (a new Mac): zsh exits 127 and launchd retries once
      # a minute rather than every 10 s.
      ThrottleInterval = 60;
      StandardOutPath = "${home}/Library/Logs/cswap-auto.log";
      StandardErrorPath = "${home}/Library/Logs/cswap-auto.log";
    };
  };
}
