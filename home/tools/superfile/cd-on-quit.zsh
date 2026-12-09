# sf — superfile, then cd to the directory you quit in. The superfile twin of
# yazi's `yy`; plain `spf` leaves the shell where it was, like `y`.
#
# With cd_on_quit = true, spf writes `cd '<dir>'` to its lastdir file on quit,
# with any ' in the path escaped as '\''. The directory is unquoted out of that
# line with (Q) rather than by sourcing the file, so nothing in it ever runs.
sf() {
  local lastdir dir
  lastdir="$(command superfile path-list --lastdir-file)" || return
  # A plain `spf` run leaves the file behind too. Clear it first so a crashed
  # run can't cd somewhere stale. `command`: rm is aliased to trash.
  command rm -f -- "$lastdir"
  command superfile "$@"
  [[ -f "$lastdir" ]] || return 0
  dir="$(<"$lastdir")"
  command rm -f -- "$lastdir"
  dir="${(Q)${dir#cd }}"
  if [[ -n "$dir" && "$dir" != "$PWD" ]]; then
    builtin cd -- "$dir"
  fi
}
