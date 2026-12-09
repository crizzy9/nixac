# Superfile (spf) — terminal file manager, set up to mirror tools/yazi as far
# as spf allows. lumino has no superfile module, so this one is new rather than
# ported.
#
# The keymap lives in ./hotkeys.toml so it can carry comments.
#
# yazi features spf has no equivalent for, so they are left out: the git status
# column and gitignore toggle, glow / rich / eza-tree previews, jump-to-char,
# relative motions, diff, and chorded keys (spf only binds single keys).
# zoxide_support is off on purpose: spf passes even the default "." start
# directory through `zoxide query`, so once zoxide has seen a directory with a
# dot in its name, plain `spf` would open there instead of in $PWD.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # yazi's `g i` runs lazygit. spf has no plugins or chords, but `E` hands the
  # current directory to dir_editor, so point that at lazygit. It has to cd
  # first because `lazygit -p <dir>` only accepts a repo root, not a subdirectory.
  lazygit-here = pkgs.writeShellScript "spf-lazygit" ''
    cd "$1" && exec ${lib.getExe config.programs.lazygit.package}
  '';
in
{
  programs.superfile = {
    enable = true;

    # Written to ~/.config/superfile/ because xdg.enable is set in
    # home/default.nix, which also exports XDG_CONFIG_HOME — spf reads that
    # variable, and on macOS falls back to ~/Library/Application Support
    # without it.
    settings = {
      # config.toml only carries overrides. Without this spf prints a
      # "missing fields" warning on every launch, since it expects the file
      # to list every option.
      ignore_missing_fields = true;

      # Upgrades come from `nix flake update`, not from spf's own update check.
      auto_check_update = false;

      # ── Mirrors of tools/yazi ──
      # spf's own `catppuccin` theme is the mocha flavour yazi uses.
      theme = "catppuccin";
      # sort_by = "natural" + sort_reverse = true. spf's name sort is plain
      # case-insensitive rather than natural, and always lists directories
      # first (sort_dir_first).
      default_sort_type = 0;
      sort_order_reversed = true;
      # Text previews go through bat, like yazi's piper previewer.
      code_previewer = "bat";
      # The mediainfo plugin → spf's exiftool metadata panel. Home Manager
      # installs exiftool when this is on.
      metadata = true;
      # `sf` (./cd-on-quit.zsh) reads the file this writes: yazi's `yy`.
      cd_on_quit = true;
      dir_editor = "${lazygit-here}";
    };

    hotkeys = builtins.fromTOML (builtins.readFile ./hotkeys.toml);
  };

  # nixpkgs installs the binary as `superfile`, not upstream's `spf`. The alias
  # restores the upstream name, the way `y` stands for yazi. Anything that
  # can't see aliases (the tmux popup, the sf wrappers) calls `superfile`.
  programs.zsh.shellAliases.spf = "superfile";
  programs.nushell.shellAliases.spf = "superfile";

  programs.zsh.initContent = builtins.readFile ./cd-on-quit.zsh;
  programs.nushell.extraConfig = builtins.readFile ./cd-on-quit.nu;

  # yazi's show_hidden = true. spf keeps the hidden-files toggle in this file
  # and rewrites it whenever you press `.`, so it can't be a read-only Nix
  # symlink. It's seeded once, only if missing, and your toggles stick after that.
  home.activation.superfileShowHidden = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    dotfile="${config.xdg.dataHome}/superfile/toggleDotFile"
    if [[ ! -e "$dotfile" ]]; then
      run mkdir -p "$(dirname "$dotfile")"
      run install -m 644 ${pkgs.writeText "superfile-toggleDotFile" "true"} "$dotfile"
    fi
  '';
}
