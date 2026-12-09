-- Rex: the terminal multiplexer app, set up to work like tuios and tmux.
--
-- ~/.config/rex/init.lua is an OUT-OF-STORE symlink to this file
-- (home/shell/rex/default.nix). Rex doesn't watch it: after saving, run
-- `rex config reload` or Reload Config in the command palette.
--
--   rex config check            mistakes in this file
--   rex keymap                  every binding loaded, and problems the app found
--   rex -C <client> actions     every action the app offers (rex client ls)
--
-- The keys follow home/shell/tuios/config.toml: the tmux preset with the
-- tmux.nix keys layered on top. Where tuios and tmux.nix differ, tuios wins.
-- Rex's own cmd+ shortcuts stay as shipped (cmd+k session picker, cmd+t, cmd+d...).
--
-- Not carried over, because Rex has nothing like them:
--   alt+` and prefix `     cycle layout (BSP, master-stack, scrolling)
--   prefix W               tuios workspace menu (prefix 1..9 and alt+1..5 cover it)
--   prefix ctrl+f          tuios hints (copy a URL or path by label)
--   prefix d               detach (Rex for Mac has no detach)
--   tuios-autoname hook    Rex already names tabs after the program and folder

local TERMINAL = "com.superlogical.terminal"
local SHELL = "com.superlogical.terminal.shell"
local HOME = os.getenv("HOME") or ""

-- The leader, as in tmux.nix (prefix = "C-Space") and tuios leader_key.
-- Every key after it is a sequence: ctrl+space then the key.
local P = "ctrl+space>"

-- ============================================================================
-- Custom actions
-- ============================================================================

-- Repeat after the leader without pressing it again (tmux `bind -r`, tuios
-- [keybindings] repeat). The action does its move, then enters the "repeat"
-- mode for one key. That mode binds the same keys to the same actions, so
-- ctrl+space ctrl+h ctrl+h ctrl+h keeps resizing. Any other key leaves the
-- mode and does what it normally does, as tuios does with a bare h.
-- Unlike tuios there is no 500 ms limit: the next key repeats however late.
rex.action{
  name = "resize_repeat",
  title = "Resize Pane (Repeatable)",
  description = "Resizes the focused pane by 5, then lets the same key resize again without the leader.",
  category = "Pane",
  args = { direction = "string", amount = "number?" },
  run = function(ctx, args)
    rex.client.queue("pane.resize", { direction = args.direction, amount = args.amount or 5 })
    rex.client.queue("client.mode.enter", { name = "repeat", once = true })
  end,
}

rex.action{
  name = "focus_repeat",
  title = "Focus Pane (Repeatable)",
  description = "Moves focus to the next pane that way, then lets the same key move again without the leader.",
  category = "Pane",
  args = { direction = "string" },
  run = function(ctx, args)
    rex.client.queue("pane.focus", { direction = args.direction })
    rex.client.queue("client.mode.enter", { name = "repeat", once = true })
  end,
}

-- Where rex.zsh notes each pane's folder when you run a command or cd.
local PANE_DIRS = HOME .. "/.local/state/rex-config/pwd/"

-- The focused pane's folder: what its shell last reported (OSC 7, from
-- rex.zsh), else rex.zsh's note, else the folder of the program running there.
-- The last one is rarely useful: the pane runs /usr/bin/login as root.
local function focused_dir(ctx)
  local r = rex.block.call(TERMINAL, "pwd", {})
  local p = r and r.pwd
  if p == nil or p == "" then
    if ctx ~= nil and ctx.block_id ~= nil then
      local f = io.open(PANE_DIRS .. ctx.block_id:gsub("[^%w%-]", "_"), "r")
      if f ~= nil then
        local dir = f:read("*l")
        f:close()
        if dir ~= nil and dir ~= "" then
          return dir
        end
      end
    end
    local proc = rex.block.call(TERMINAL, "process", {})
    local fg, child = proc and proc.foreground, proc and proc.child
    return (fg and fg.cwd) or (child and child.cwd)
  end
  if p:sub(1, 7) == "file://" then
    -- OSC 7 reports a file:// URL: drop the scheme and host, decode %XX.
    p = p:gsub("^file://[^/]*", ""):gsub("%%(%x%x)", function(h)
      return string.char(tonumber(h, 16))
    end)
  end
  return p
end

-- tmux display-popup / tuios type = "popup": a floating pane over the window,
-- started in the focused pane's folder, closed when the command exits.
rex.action{
  name = "popup",
  title = "Open Popup",
  description = "Runs a command in a floating pane, started in the focused pane's folder. It closes when the command exits.",
  category = "Pane",
  args = { command = "string", width = "number?", height = "number?" },
  run = function(ctx, args)
    local w, h = args.width or 0.8, args.height or 0.8
    local options = { command = { args.command } }
    local cwd = focused_dir(ctx)
    if cwd ~= nil then
      options.cwd = cwd
    end
    local _, err = rex.session.new_layer{
      bounds = { (1 - w) / 2, (1 - h) / 2, w, h },
      focus = true,
      layout = rex.layout.block{ flavor = SHELL, options = options },
    }
    if err ~= nil then
      error(err, 0)
    end
  end,
}

-- tmux C-g sesh / tuios ctrl+g tuios-sesh: Rex sessions plus zoxide's folders.
-- A session switches to it. A folder switches to the session named after the
-- folder, creating it there first if it is missing.
local function zoxide_dirs()
  local user = os.getenv("USER") or ""
  local candidates = {
    "/etc/profiles/per-user/" .. user .. "/bin/zoxide",
    HOME .. "/.nix-profile/bin/zoxide",
    "/opt/homebrew/bin/zoxide",
    "zoxide",
  }
  for _, bin in ipairs(candidates) do
    local r = rex.exec({ bin, "query", "-l" }, { timeout = 5 })
    if r ~= nil and r.ok then
      local dirs = {}
      for line in r.stdout:gmatch("[^\n]+") do
        dirs[#dirs + 1] = line
      end
      return dirs
    end
  end
  return {}
end

local function tilde(p)
  if HOME ~= "" and p:sub(1, #HOME) == HOME then
    return "~" .. p:sub(#HOME + 1)
  end
  return p
end

-- Session folders. A session that ctrl+g opens for a folder remembers it, and
-- new tabs and splits in that session start there (tmux: the session's start
-- directory). In other sessions they start in the focused pane's folder.
-- Rex has no per-session setting for this, so the map lives in a file of its
-- own. The keys below go through session_tab_new and session_split; rex.zsh
-- reads the same map so that panes opened by buttons and menus follow too.
local SESSION_DIRS = HOME .. "/.local/state/rex-config/session-dirs.json"

local function read_session_dirs()
  local f = io.open(SESSION_DIRS, "r")
  if f == nil then
    return {}
  end
  local text = f:read("*a")
  f:close()
  local t = rex.json.decode(text)
  if type(t) ~= "table" then
    return {}
  end
  return t
end

local function remember_session_dir(session_id, dir, sessions)
  local t = read_session_dirs()
  -- Forget sessions that no longer exist.
  local live = {}
  for _, s in ipairs(sessions or {}) do
    live[s.session_id] = true
  end
  for id in pairs(t) do
    if not live[id] then
      t[id] = nil
    end
  end
  t[session_id] = dir
  rex.exec({ "/bin/mkdir", "-p", (SESSION_DIRS:match("^(.*)/")) })
  local f = io.open(SESSION_DIRS, "w")
  if f ~= nil then
    f:write(rex.json.encode(t))
    f:close()
  end
end

local function session_dir(ctx)
  local dir = ctx.session_id and read_session_dirs()[ctx.session_id]
  if dir == nil then
    return nil
  end
  -- A folder that has since gone falls back to Rex's own behaviour. (io.open
  -- opens a folder here; os.rename(dir, dir) always fails on one in Rex's Lua.)
  local f = io.open(dir, "r")
  if f == nil then
    return nil
  end
  f:close()
  return dir
end

rex.action{
  name = "sesh",
  title = "Sessions and Projects",
  description = "Lists Rex sessions and zoxide's folders. A folder opens the session named after it, creating it there first.",
  category = "Session",
  keywords = "sesh zoxide project folder session switch",
  run = function(ctx, args)
    local list, err = rex.call("session.list")
    if list == nil then
      error(err, 0)
    end

    local by_label, items = {}, {}
    for _, s in ipairs(list.sessions or {}) do
      by_label[s.label] = s.session_id
      items[#items + 1] = { id = "s:" .. s.session_id, title = s.label, subtitle = "Session" }
    end
    for _, d in ipairs(zoxide_dirs()) do
      if #items >= 2000 then
        break
      end
      items[#items + 1] = { id = "d:" .. d, title = tilde(d), subtitle = "Folder" }
    end

    local pick = rex.ui.pick{ title = "Sessions and projects", items = items }
    if pick == nil then
      return -- cancelled
    end

    local kind, value = pick:match("^(%a):(.*)$")
    local session_id = value
    if kind == "d" then
      local name = value:match("([^/]+)/*$") or value
      session_id = by_label[name]
      if session_id == nil then
        local made, err2 = rex.call("session.create", {
          label = name,
          initial_windows = {
            { layout = rex.layout.block{ flavor = SHELL, options = { cwd = value } } },
          },
        })
        if made == nil then
          error(err2, 0)
        end
        session_id = made.session_id
      end
      remember_session_dir(session_id, value, list.sessions)
    end
    rex.client.queue("session.select", { session_id = session_id })
  end,
}

rex.action{
  name = "session_tab_new",
  title = "New Tab in Session Folder",
  description = "Opens a tab in the session's folder when ctrl+g opened the session for one, else in the focused pane's folder.",
  category = "Tab",
  run = function(ctx, args)
    local dir = session_dir(ctx) or (ctx.block_id ~= nil and focused_dir(ctx)) or nil
    if dir == nil then
      rex.client.queue("client.tab.new")
      return
    end
    local _, err = rex.session.new_window{
      layout = rex.layout.block{ flavor = SHELL, options = { cwd = dir } },
    }
    if err ~= nil then
      error(err, 0)
    end
  end,
}

-- pane.split's directions as session.new_split takes them.
local SPLITS = {
  right = { "horizontal", "after" },
  left = { "horizontal", "before" },
  down = { "vertical", "after" },
  up = { "vertical", "before" },
}

rex.action{
  name = "session_split",
  title = "Split Pane in Session Folder",
  description = "Splits the focused pane, starting the new one in the session's folder when ctrl+g opened the session for one, else in the focused pane's folder.",
  category = "Pane",
  args = { direction = "string" },
  run = function(ctx, args)
    if ctx.block_id == nil then
      rex.client.queue("pane.split", { direction = args.direction })
      return
    end
    local dir = session_dir(ctx) or focused_dir(ctx)
    if dir == nil then
      rex.client.queue("pane.split", { direction = args.direction })
      return
    end
    local direction = args.direction
    if direction == "auto" then
      -- As Rex's own auto split does: split the longer side.
      local s = rex.block.call(TERMINAL, "size", {}) or {}
      local w = (s.columns or 0) * (s.cell_width_px or 1)
      local h = (s.rows or 0) * (s.cell_height_px or 1)
      direction = (w >= h) and "right" or "down"
    end
    local split = SPLITS[direction] or SPLITS.right
    local _, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = split[1],
      side = split[2],
      focus = true,
      layout = rex.layout.block{ flavor = SHELL, options = { cwd = dir } },
    }
    if err ~= nil then
      error(err, 0)
    end
  end,
}

-- ============================================================================
-- Keys without the leader
-- ============================================================================

-- ctrl+h/j/k/l move between panes, and between nvim splits inside nvim
-- (tmux vim-tmux-navigator, tuios nvim_navigation). Rex can't see nvim behind
-- atuin's pty-proxy, just as tmux's ps check couldn't, so nvim says so itself:
-- neovim/lazyvim/lua/config/rex_navigator.lua writes a marker named after
-- this pane while it runs. With the marker, the key goes to nvim, which moves
-- between its splits and calls `rex focus` at an edge. Without it, Rex moves
-- focus. A marker whose nvim has died is removed on the next key.
local NVIM_PANES = HOME .. "/.cache/rex/nvim-panes/"

local function marker_name(id)
  return (tostring(id):gsub("^block:", ""):gsub("[^%w%-]", "_"))
end

local function pane_runs_nvim(block_id)
  if block_id == nil then
    return false
  end
  local path = NVIM_PANES .. marker_name(block_id)
  local f = io.open(path, "r")
  if f == nil then
    return false
  end
  local pid = f:read("*l")
  f:close()
  if pid ~= nil and pid:match("^%d+$") then
    local r = rex.exec({ "/bin/kill", "-0", pid }, { timeout = 2 })
    if r ~= nil and r.ok then
      return true
    end
  end
  os.remove(path)
  return false
end

-- An action, not a function bound to the key: only an action can ask the app
-- to do something (rex.client.queue). A function binding has no way to, so
-- it can only pass the key on or drop it.
rex.action{
  name = "nav",
  title = "Focus Pane or Nvim Split",
  description = "Moves focus to the pane that way, or passes the key to nvim when nvim runs in the pane.",
  category = "Pane",
  args = { key = "string", direction = "string?" },
  run = function(ctx, args)
    if pane_runs_nvim(ctx.block_id) then
      rex.client.queue("pane.send_key", { key = args.key })
    elseif args.direction ~= nil then
      rex.client.queue("pane.focus", { direction = args.direction })
    else
      -- tmux: C-\ select-pane -l. Navigate Back is Rex's "previous pane".
      rex.client.queue("client.navigate.back")
    end
  end,
}

rex.bind("ctrl+h", "nav", { key = "ctrl+h", direction = "left" })
rex.bind("ctrl+j", "nav", { key = "ctrl+j", direction = "down" })
rex.bind("ctrl+k", "nav", { key = "ctrl+k", direction = "up" })
rex.bind("ctrl+l", "nav", { key = "ctrl+l", direction = "right" })
rex.bind("ctrl+\\", "nav", { key = "ctrl+\\" })

-- tmux: bind -n M-h/j/k/l resize-pane 5 (tuios: the same keys).
-- AeroSpace binds alt-h/j/k/l (home/desktop/aerospace.nix), so these only
-- arrive once it stops. The leader versions below always work.
rex.bind("alt+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("alt+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("alt+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("alt+l", "pane.resize", { amount = 5, direction = "right" })

-- tmux: bind -n M-1..5 select-window (tuios: opt+1..5 show workspace).
-- AeroSpace leaves alt-1..5 free for this. Tabs count from 1, like base-index 1.
for i = 1, 5 do
  rex.bind("alt+" .. i, "client.tab.goto", { index = i })
end

-- tmux: bind -n C-g sesh connect / tuios ctrl+g tuios-sesh popup.
rex.bind("ctrl+g", "sesh")

-- tuios: command_palette = ["ctrl+shift+p"]. Rex also keeps shift+cmd+p.
rex.bind("ctrl+shift+p", "client.palette.toggle")

-- Rex's own new-tab and split keys, rebound so they start in the session's
-- folder too (see session_dir). Outside such a session they act as shipped.
-- The menu bar's New Tab and Split items still do Rex's own thing.
rex.bind("cmd+t", "session_tab_new")
rex.bind("cmd+d", "session_split", { direction = "right" })
rex.bind("shift+cmd+right", "session_split", { direction = "right" })
rex.bind("shift+cmd+d", "session_split", { direction = "down" })
rex.bind("shift+cmd+down", "session_split", { direction = "down" })
rex.bind("shift+cmd+left", "session_split", { direction = "left" })
rex.bind("shift+cmd+up", "session_split", { direction = "up" })
rex.bind("cmd+enter", "session_split", { direction = "auto" })

-- ============================================================================
-- Keys after the leader (ctrl+space, then the key)
-- ============================================================================

-- Windows (tmux) / workspaces (tuios) are tabs in Rex.
rex.bind(P .. "c", "session_tab_new")
rex.bind(P .. "n", "client.tab.next")
rex.bind(P .. "p", "client.tab.previous")
for i = 1, 9 do
  rex.bind(P .. i, "client.tab.goto", { index = i })
end
rex.bind(P .. ",", "client.tab.rename")
rex.bind(P .. "shift+7", "client.tab.close") -- &

-- Sessions.
rex.bind(P .. "s", "session.switch")
rex.bind(P .. "w", "pane.go_to") -- every session, tab and pane in one list
rex.bind(P .. "shift+9", "session.previous") -- (
rex.bind(P .. "shift+0", "session.next") -- )
rex.bind(P .. "shift+4", "session.rename") -- $

-- tmux: prefix C-Space switch-client -l, prefix Space last-window, prefix ;
-- last-pane (tuios: last_session on L and ctrl+space, last_workspace on space).
-- Rex keeps one history of where you were across panes, tabs and sessions,
-- and Navigate Back steps through it, so all four go there.
rex.bind(P .. "ctrl+space", "client.navigate.back")
rex.bind(P .. "shift+l", "client.navigate.back") -- L
rex.bind(P .. "space", "client.navigate.back")
rex.bind(P .. ";", "client.navigate.back")

-- Splits. tmux.nix: prefix h side by side, prefix v stacked. tuios also keeps
-- the preset's % | \ and " -.
rex.bind(P .. "h", "session_split", { direction = "right" })
rex.bind(P .. "shift+5", "session_split", { direction = "right" }) -- %
rex.bind(P .. "shift+\\", "session_split", { direction = "right" }) -- |
rex.bind(P .. "\\", "session_split", { direction = "right" })
rex.bind(P .. "v", "session_split", { direction = "down" })
rex.bind(P .. "shift+'", "session_split", { direction = "down" }) -- "
rex.bind(P .. "-", "session_split", { direction = "down" })

-- Panes.
-- tmux: bind-key x kill-pane, which closes the window along with its last
-- pane. Rex's pane.close leaves a tab's only pane open, so close the tab then.
rex.action{
  name = "pane_close",
  title = "Close Pane or Tab",
  description = "Closes the focused pane, or its tab when it is the tab's only pane.",
  category = "Pane",
  run = function(ctx, args)
    local list = rex.session.list_blocks{}
    local blocks = (list and list.blocks) or {}
    local window = nil
    for _, b in ipairs(blocks) do
      if b.block_id == ctx.block_id then
        window = b.window_id
      end
    end
    local count = 0
    for _, b in ipairs(blocks) do
      if window ~= nil and b.window_id == window and b.placement == "placed" then
        count = count + 1
      end
    end
    if window ~= nil and count == 1 then
      rex.client.queue("client.tab.close")
    else
      rex.client.queue("pane.close")
    end
  end,
}
rex.bind(P .. "x", "pane_close")
rex.bind(P .. "z", "pane.zoom")
rex.bind(P .. "o", "pane.focus_next")
rex.bind(P .. "shift+1", "pane.move_to_new_tab") -- ! break-pane
rex.bind(P .. "[", "pane.copy_mode.enter") -- vi keys by default: v, ctrl+v, y

-- tmux: prefix C-l = send C-l + clear-history. tuios moved the clear to l,
-- because ctrl+l resizes after the leader.
rex.bind(P .. "l", "com.superlogical.terminal.clear")

-- Command palette (tuios: prefix : and prefix P).
rex.bind(P .. "shift+;", "client.palette.toggle") -- :
rex.bind(P .. "shift+p", "client.palette.toggle") -- P

-- tmux display-popup keys (tuios [[keybindings.command]] popups).
rex.bind(P .. "shift+k", "popup", { command = "lazygit" }) -- K
rex.bind(P .. "shift+f", "popup", { command = "yazi" }) -- F
rex.bind(P .. "shift+s", "popup", { command = "superfile" }) -- S

-- Repeatable keys (see resize_repeat above). tuios prefix_mode: ctrl+h/j/k/l
-- and shift+arrows resize, the arrows move focus.
local repeat_keys = {
  { "ctrl+h", "resize_repeat", "left" },
  { "ctrl+j", "resize_repeat", "down" },
  { "ctrl+k", "resize_repeat", "up" },
  { "ctrl+l", "resize_repeat", "right" },
  { "shift+left", "resize_repeat", "left" },
  { "shift+down", "resize_repeat", "down" },
  { "shift+up", "resize_repeat", "up" },
  { "shift+right", "resize_repeat", "right" },
  { "left", "focus_repeat", "left" },
  { "down", "focus_repeat", "down" },
  { "up", "focus_repeat", "up" },
  { "right", "focus_repeat", "right" },
}
for _, k in ipairs(repeat_keys) do
  rex.bind(P .. k[1], k[2], { direction = k[3] })
  rex.bind("repeat/" .. k[1], k[2], { direction = k[3] })
end
