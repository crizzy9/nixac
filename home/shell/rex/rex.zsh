# Rex panes. Sourced from .zshrc (home/shell/rex/default.nix) only when
# TERM_PROGRAM is rex. Edits apply to new shells at once; nothing to rebuild.
#
#   1. Report the folder to Rex at every prompt (OSC 7). Rex can't read it from
#      the process: the pane runs /usr/bin/login and atuin's pty-proxy, whose
#      folders aren't the shell's. init.lua's popups and keys use it.
#   2. Note this pane's folder whenever you run a command or change folder, in
#      ~/.local/state/rex-config/pwd/<pane>. Only typing counts, so a command
#      that finishes in a background tab doesn't make that tab "current".
#   3. A pane's first shell, when Rex started it in the home folder (Rex's own
#      new-tab and split buttons and menus always do; init.lua's keys pass a
#      folder), moves to:
#        - the session's folder, when ctrl+g opened the session for one
#          (init.lua writes session-dirs.json);
#        - otherwise the folder of the pane you last worked in, preferring
#          panes in the same tab, so a split follows the pane it came from and
#          a new tab follows the tab you were in.
#
# Off under tmux and tuios inside Rex: their panes aren't Rex's.
[[ $TERM_PROGRAM == rex && -n $REX_BLOCK && -z $TMUX && $TUIOS_ENV != 1 ]] || return 0

typeset -g _rex_state=$HOME/.local/state/rex-config
typeset -g _rex_pane=${REX_BLOCK//[^A-Za-z0-9-]/_}

_rex_report_pwd() {
  emulate -L zsh
  local LC_ALL=C url="" ch
  for ch in ${(s::)PWD}; do
    if [[ $ch == [A-Za-z0-9/._~-] ]]; then
      url+=$ch
    else
      url+=$(printf '%%%02X' "'$ch")
    fi
  done
  printf '\e]7;file://%s%s\e\\' "$HOST" "$url"
}

_rex_note_pwd() {
  print -r -- $PWD >| $_rex_state/pwd/$_rex_pane
} 2>/dev/null

autoload -Uz add-zsh-hook
add-zsh-hook precmd _rex_report_pwd
add-zsh-hook preexec _rex_note_pwd
add-zsh-hook chpwd _rex_note_pwd

() {
  emulate -L zsh
  [[ -d $_rex_state/pwd && -d $_rex_state/started ]] ||
    mkdir -p $_rex_state/{pwd,started} || return
  # Once per pane. A marker named after the pane keeps a shell started inside
  # this one (nix develop, devenv shell, plain zsh) where it is, and so does a
  # shell Rex restarts after a server restart: it comes back in its last
  # folder and keeps its pane.
  local marker=$_rex_state/started/$_rex_pane
  [[ -e $marker ]] && return
  : >| $marker
  # Files of long-gone panes.
  find $_rex_state/{started,pwd} -type f -mtime +30 -delete &>/dev/null &!

  if [[ $PWD == $HOME && -x $REX_BIN_DIR/rex && $REX_BLOCK != *[^A-Za-z0-9:-]* ]]; then
    # Prints "D <session folder>", then "W <pane>" for the other panes in this
    # tab and "S <pane>" for the rest of the session.
    local out line dir
    local -a win ses newest
    out=$($REX_BIN_DIR/rex --timeout 2s do -e '
      local me = "'$REX_BLOCK'"
      local f = io.open(os.getenv("HOME") .. "/.local/state/rex-config/session-dirs.json", "r")
      if f ~= nil then
        local t = rex.json.decode(f:read("*a")) or {}
        f:close()
        if t[rex.session_id] ~= nil then print("D " .. t[rex.session_id]) end
      end
      for _, w in ipairs(rex.session.view().windows or {}) do
        local mine, ids = false, {}
        for _, l in ipairs(w.layers or {}) do
          for _, b in ipairs(l.blocks or {}) do
            if b.block_id == me then mine = true else ids[#ids + 1] = b.block_id end
          end
        end
        for _, id in ipairs(ids) do print((mine and "W " or "S ") .. id) end
      end
    ' 2>/dev/null)
    for line in ${(f)out}; do
      case $line in
        ("D "*) dir=${line#D } ;;
        ("W "*) win+=(${${line#W }//[^A-Za-z0-9-]/_}) ;;
        ("S "*) ses+=(${${line#S }//[^A-Za-z0-9-]/_}) ;;
      esac
    done
    if [[ -z $dir || ! -d $dir ]]; then
      dir=
      (( $#win )) && newest=($_rex_state/pwd/(${~${(j:|:)win}})(N.om[1]))
      (( $#newest == 0 && $#ses )) && newest=($_rex_state/pwd/(${~${(j:|:)ses}})(N.om[1]))
      (( $#newest )) && dir=$(<$newest[1])
    fi
    [[ -n $dir && -d $dir && $dir != $PWD ]] && builtin cd -- $dir
  fi
  _rex_note_pwd
}
