# Rex: the terminal multiplexer app (Rex for Mac), tried beside tuios and tmux.
#
# The app installs and updates itself, so Nix only manages its config.
#
# init.lua is an OUT-OF-STORE symlink into this repo, like tuios/config.toml:
# edit it here and run `rex config reload` (Rex doesn't watch the file).
# Nothing to rebuild.
#
# What lives where:
#   init.lua   keys, custom actions (popups, sesh picker, repeatable resize)
#   neovim/lazyvim/lua/config/rex_navigator.lua
#              the nvim half of ctrl+h/j/k/l: marks the pane as nvim and
#              hands the key back to Rex at a split edge
{
  config,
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
}
