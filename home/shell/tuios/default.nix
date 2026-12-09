# tuios — terminal window manager / multiplexer, replacing tmux + sesh. lumino
# has no tuios module, so this is new rather than ported.
#
# The binary comes from Homebrew (darwin/homebrew.nix; `brew install tuios` in
# the home-manager-only output), not nixpkgs: Homebrew carries the current
# release and the daemon, the client and the Claude Code hooks must all be the
# same build, so one install is better than two.
#
# config.toml and bin/ are OUT-OF-STORE symlinks into this repo. tuios watches
# config.toml and applies a save at once, and also writes to it itself (the
# settings page, `tuios keybinds unbind`, `tuios set-config`), so it cannot be
# a read-only store path. Hooks in [hooks] are read once, at daemon start:
# `tuios restart-server` after changing one.
#
# What lives where:
#   config.toml              keybindings, appearance, [hooks], [[keybindings.command]]
#   bin/tuios-sesh           sesh replacement: sessions + zoxide + fd → switch/create
#   bin/tuios-autoname       hook: names an auto-named session after its folder
#   bin/tuios-claude-title   Claude Code hook: workspace tab = conversation title.
#                            Wired by hand in ~/.claude/settings.json (not Nix
#                            managed); KEYS.md has the one-liner.
#   bin/tuios-resize         alt+h/j/k/l and prefix ctrl+h/j/k/l: resize the
#                            way tmux's resize-pane does
#   KEYS.md                  the pickers and the keys to reach them
#
# Pane names need nothing: a pane with no custom name shows the title its
# program sets, and Claude Code sets the conversation title there.
{
  config,
  lib,
  host,
  ...
}:
let
  dir = "${host.repoDir}/home/shell/tuios";
in
{
  xdg.configFile = {
    "tuios/config.toml" = {
      source = config.lib.file.mkOutOfStoreSymlink "${dir}/config.toml";
      # The pre-nix config.toml was a plain file in the same place; its content
      # is this repo's config.toml now. force lets activation replace it.
      force = true;
    };
    "tuios/bin" = {
      source = config.lib.file.mkOutOfStoreSymlink "${dir}/bin";
      force = true;
    };
  };

  # Ctrl-G at a plain shell prompt (outside tuios) opens the same picker the
  # ctrl+g popup opens inside tuios. Inside a pane tuios takes the key first.
  # Under tmux the sesh widget in shell/zsh/fzf-widgets.zsh still wins.
  #
  # The bindkey goes through zvm_after_init_commands, not straight into
  # .zshrc: zsh-vi-mode initialises on the first prompt and rebuilds the vi
  # keymaps then, which would drop a binding made earlier. fzf-widgets.zsh
  # uses the zvm_after_init function for the same reason.
  programs.zsh.initContent = lib.mkAfter ''
    function tuios-sesh-widget() {
      exec </dev/tty
      exec <&1
      ${config.xdg.configHome}/tuios/bin/tuios-sesh
      # After the picker closes, or after detaching from the session it
      # attached, redraw the prompt it drew over.
      zle reset-prompt > /dev/null 2>&1 || true
    }
    zle -N tuios-sesh-widget
    if [[ -z "$TMUX" ]]; then
      zvm_after_init_commands+=("bindkey -M viins '^g' tuios-sesh-widget")
    fi
  '';

  home.shellAliases = {
    t = "tuios";
    ta = "tuios attach";
    tl = "tuios ls";
  };
}
