# sf — superfile, then cd to the directory you quit in. The superfile twin of
# yazi's `yy`; plain `spf` leaves the shell where it was. See cd-on-quit.zsh.
def --env sf [...args] {
  let lastdir = (^superfile path-list --lastdir-file | str trim)
  rm -fp $lastdir
  ^superfile ...$args
  if ($lastdir | path exists) {
    # `cd '<dir>'`, with any ' in the path escaped as '\''.
    let dir = (open --raw $lastdir | str replace -r "^cd '" "" | str replace -r "'$" "" | str replace -a "'\\''" "'")
    rm -fp $lastdir
    if $dir != "" and $dir != $env.PWD {
      cd $dir
    }
  }
}
