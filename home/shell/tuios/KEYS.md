# tuios keys on nixac

The leader ("prefix") is `ctrl+space`, with the tmux preset, so tmux's keys
after the leader still work. A tmux *window* is a tuios *workspace*; a tmux
*pane* is a tuios *window*. Edit `config.toml`; a save applies at once.

AeroSpace grabs most Alt chords system-wide and macOS owns `ctrl+arrows`.
The Alt keys used here are tmux's: ``alt+` `` (cycle layout), `alt+1`..`alt+5`
(show workspace 1..5, tuios's own `opt+1..5`) and `alt+h/j/k/l` (resize).
AeroSpace leaves ``alt+` `` and `alt+1..5` free; `alt+h/j/k/l` arrive only
once `home/desktop/aerospace.nix` stops binding them. Each has a prefix twin.
tuios's own Alt defaults that AeroSpace eats are dead; the prefix twin is in
the tables below (`alt+n`/`alt+p` → prefix `o` / prefix `ctrl+t p`,
`alt+shift+n/p` → prefix `)`/`(`, `opt+6..9` → prefix `6`..`9`,
`opt+shift+6..9` → prefix `W` then shift+digit). AeroSpace does not bind
`alt+space`; if the launcher does not open on it, another app holds it
(prefix `a` opens it too).

Checking a key: `tuios keybinds explain <key>` takes the key AFTER the
leader on its own (`explain w`) and lists its prefix row; a chord such as
`"ctrl+space w"` always reads as free. For a command key such as `alt+h`,
explain's "forwarded to the pane" row is wrong: tuios runs the entry and the
pane never gets the key. Under the tmux preset, `tuios keybinds list` prints
the minimize/layout/tape menus at `m`/`L`/`T`, which is wrong here (they are
`ctrl+t m`/`L`/`T`); the workspace menu prints at `W`, which is right.
`tuios keybinds cheatsheet tmux` and this file have the real keys.

## Move around

| Key | Does |
|---|---|
| `ctrl+h/j/k/l` | Focus the pane in that direction. Inside Neovim it moves between splits first and hands over at the edge. |
| `alt+h/j/k/l` | Resize as tmux's `resize-pane` does: the same border tmux moves, in the key's direction, so `alt+h` on the right pane of two grows it leftwards. 5 cells, or 4 when tuios has to move a nested pane's left/top border. A zoomed pane is unzoomed first, as in tmux. Differences tuios brings: in BSP, panes beyond the moved border keep their proportions, so a second border can shift a few cells; a centred master resizes symmetrically; in the scrolling layout `h`/`l` narrow/widen the column instead. |
| prefix `ctrl+h/j/k/l` or prefix `shift+arrows` | The same resize, for when Alt doesn't arrive. It repeats: `ctrl+space`, then `ctrl+h ctrl+h ctrl+h`, ctrl held, each within 0.5 s. A bare `h` ends it and goes to the pane. Tap, don't hold: Karabiner's home-row mods turn a held `j`/`k`/`l` into a modifier. |
| ``alt+` `` or prefix `` ` `` | Cycle the layout: BSP, master-stack, scrolling |
| prefix `1`..`9`, or `alt+1`..`alt+5` | Show workspace 1..9 |
| prefix `W` then `!` `@` `#` … `(` | Move the pane to workspace 1..9 and follow it (shift+digit). `W` then a digit just shows it, `W r` renames it. |
| prefix `!` | Move the pane to the first empty workspace and follow it |
| prefix `o` | Next pane, once per leader press. Previous pane is prefix `ctrl+t p` |
| prefix `;` | Back to the last pane |
| prefix `q` | Big labels on each pane; type one to focus it |
| `ctrl+g` | Sessions and projects picker, the sesh replacement (below) |
| prefix `G` | Go-to picker (below) |
| `ctrl+shift+p` | Command palette; `#` searches actions. Also prefix `:` |
| prefix `a` | App launcher |
| prefix `esc` | Leave terminal mode for window mode |

## Find something and jump to it

Pick by what you know, not by which list it is in:

| You know | Key | What opens |
|---|---|---|
| **A Claude task** | prefix `G`, then type `@` | The go-to picker filtered to agents. Each row shows harness, session › workspace › pane (the pane is named after the Claude conversation) and its last message; type to fuzzy-search them. `@needs:you` keeps the ones waiting on you, `@harness:claude-code` only Claude. `enter` goes there, in any session. |
| What needs you now | prefix `i` | Agents view (Inbox). `f` steps the filter (needs you → each kind → every agent), `/` searches with selector terms (`harness:claude-code state:needs_input`), `enter` goes to the pane, `ctrl+]` zooms it and back. `space` opens the prompt it waits on: `a` approve, `A` always, `d` reject, `tab` type an answer. |
| A project folder | `ctrl+g` | tuios-sesh: running sessions plus zoxide folders, `^f` folders two deep under `~`. `enter` on a folder switches to the session named after it, creating it there if missing. `^d` kills the session under the cursor. |
| A session name | prefix `s` | Session switcher. A name that matches nothing creates that session. `ctrl+r` renames, `ctrl+d` deletes. |
| A workspace | prefix `w` | Workspace switcher for this session |
| Text on a pane's screen | prefix `/` | Pane navigator: every session › workspace › pane with a preview (live for this session, a snapshot for others). `/` searches names, folders, commands and the last 40 screen lines. `v` flips tree / flat / cards. |
| Anything | prefix `G` | Go-to picker: agents, sessions and workspaces, plus panes once you type. The first row is where you were last, so prefix `G` `enter` goes back. `@` `#` `!` filter to agents, sessions, workspaces. |
| It is on screen | prefix `q` | Big labels on each pane; type one |
| The newest dock message (e.g. a Claude notification) | prefix `j` | Jump to the pane it came from |
| The newest finished turn you haven't seen | prefix `O` | Jump to it; `O` again goes to the next older one |

In every list: `up`/`down`, `ctrl+p`/`ctrl+n`, `j`/`k` (when there is no
filter to type into), `home`/`end`, `pgup`/`pgdn`, `ctrl+u` clears the filter.

## Panes, workspaces, sessions (after `ctrl+space`)

| Key | Does | tmux equivalent |
|---|---|---|
| `h` or `%` `\|` `\` | Split side by side | `prefix h` |
| `v` or `"` `-` | Split stacked | `prefix v` |
| `x` | Close pane | `prefix x` |
| `z` | Zoom pane | `prefix z` |
| `;` | Last pane | |
| `E` / `R` | Equalize / rotate splits | |
| `T` | Rename pane | |
| `c` / `n` / `p` / `1`..`9` | New / next / previous / numbered workspace | windows |
| `space` | Last workspace | `prefix Space` |
| `,` | Rename workspace | |
| `L` or `ctrl+space` | Last session | `prefix C-Space` |
| `$` | Rename session | |
| `(` / `)` | Previous / next session | |
| `d` | Detach | |
| `[` | Copy / scrollback mode | `C-[` |
| `]` | Paste newest buffer, `=` choose a buffer | |
| `l` | Clear scrollback and the screen above the prompt | `prefix C-l` |
| `ctrl+h/j/k/l` | Resize by 5 in tmux's direction, repeating (also `alt+h/j/k/l` without the prefix) | `M-h/j/k/l` |
| `` ` `` | Cycle layout (also ``alt+` `` without the prefix) | ``M-` `` |
| `W` | Workspace menu: move the pane (shift+digit), show, rename | |
| `ctrl+f` | Hints: label URLs/paths on screen, type one to copy | |
| `K` | Lazygit popup | `prefix K` |
| `F` | Yazi popup | `prefix F` |
| `S` | Superfile popup | `prefix S` |
| `g` | Scratch terminal over the layout | |
| `e` / `b` | Focus / toggle the right rail | |
| `U` | New worktree session from this repo | |
| `k` | Keybind manager | |
| `?` | Help | |
| `ctrl+t` … | The tuios menu: the keys the tmux preset displaced (`p` previous pane, `m` minimize, `L` layout, `T` tapes) | |

## The right rail

Prefix `e` focuses it and `esc` or `s` leaves. Sections: sessions,
terminals, files, agents. `j`/`k`/`ctrl+n`/`ctrl+p` move, `tab` cycles
sessions → terminals → agents (`j`/`k` reach files), `enter` activates,
`/` finds a pane in any session (or filters by `@state`), `m` opens the
row's menu. `r` renames, except on an agent row, where it replies to the
agent, and on a file row, where it renames the file. `x` opens the row's
menu on Close/Kill (nothing dies without a second key); on an agent row
it drops the newest queued message and on a file row it cuts the file.
`f`/`o` filter and sort the agents.

An agent row shows the pane name (Claude's conversation title), its state
glyph, what it is doing now, and with the status line feed installed its
model, context use and cost.

## What is automatic

- A pane with no custom name shows its program's title, so a Claude pane
  is named after the conversation. Prefix `T` sets a custom name; set it
  empty to go back to the title.
- `bin/tuios-autoname` (daemon hook, loaded by `tuios restart-server`)
  renames a session tuios named itself (`session-N`) after the folder its
  pane is in. Panes started before the rename keep the old name in
  `$TUIOS_SESSION`, so from them pass `-s <name>` or no session flag.
- `bin/tuios-claude-title` copies a Claude pane's title onto its workspace
  tab, once it is a Claude Code hook. It is wired by hand, because
  `~/.claude/settings.json` is not Nix-managed:

  ```sh
  jq '.hooks.UserPromptSubmit += [{"hooks":[{"type":"command","command":"~/.config/tuios/bin/tuios-claude-title","timeout":5}]}]
      | .hooks.Stop += [{"hooks":[{"type":"command","command":"~/.config/tuios/bin/tuios-claude-title","timeout":5}]}]' \
    ~/.claude/settings.json > ~/.claude/settings.json.new && mv ~/.claude/settings.json.new ~/.claude/settings.json
  ```

  A later `tuios integration install` rewrites that file but keeps entries
  it did not write; check with `jq .hooks ~/.claude/settings.json`.
- The Claude status line feed (model, context, cost on the rail) is opt-in:
  `tuios integration install claude-code --statusline`.
