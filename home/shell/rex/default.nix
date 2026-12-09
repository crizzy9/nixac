# Rex: the terminal multiplexer app (Rex for Mac), tried beside tuios and tmux.
#
# The app installs and updates itself, so Nix only manages its config.
#
# init.lua is an OUT-OF-STORE symlink into this repo, like tuios/config.toml:
# edit it here and run `rex config reload` (Rex doesn't watch the file).
# rex.zsh is sourced from this repo by path, so edits reach new shells at once.
# Nothing to rebuild for either.
#
# What lives where:
#   init.lua   keys, custom actions (popups, sesh picker, repeatable resize,
#              new tabs and splits in the session's folder)
#   rex.zsh    reports the shell's folder to Rex and notes it per pane; moves a
#              new pane's shell to its session's folder, else to the folder of
#              the pane you last worked in (covers Rex's buttons and menus)
#   neovim/lazyvim/lua/config/rex_navigator.lua
#              the nvim half of ctrl+h/j/k/l: marks the pane as nvim and
#              hands the key back to Rex at a split edge
#
# State outside the repo, per machine: ~/.local/state/rex-config/
#   session-dirs.json   session → folder, written by the ctrl+g picker
#   started/            one marker per pane whose first shell has run
#   pwd/                each pane's folder, noted when you run a command or cd
{
  config,
  lib,
  host,
  ...
}:
let
  dir = "${host.repoDir}/home/shell/rex";
in
{
  xdg.configFile."rex/init.lua" = {
    source = config.lib.file.mkOutOfStoreSymlink "${dir}/init.lua";
    # The first init.lua was a plain file in the same place; its content is
    # this repo's init.lua now. force lets activation replace it.
    force = true;
  };

  programs.zsh.initContent = lib.mkAfter ''
    # Rex panes: report the folder, start new panes in the session's folder.
    if [[ $TERM_PROGRAM == rex && -r ${dir}/rex.zsh ]]; then
      source ${dir}/rex.zsh
    fi
  '';
}
