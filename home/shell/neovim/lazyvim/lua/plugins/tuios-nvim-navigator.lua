-- Inside a tuios pane, <C-h/j/k/l> move between nvim splits and, at a split
-- edge, hand the key back to tuios, which moves to the neighbouring pane.
--
-- The tuios side is appearance.nvim_navigation = true and the same four keys
-- on terminal_focus_* in home/shell/tuios/config.toml. The plugin announces
-- itself over a private OSC when it loads, so tuios forwards the key to nvim
-- instead of acting on it; shells and other programs keep the tuios behaviour.
--
-- vim-tmux-navigator.lua does the same job under tmux and is off here. Both
-- declare the keys in `keys` so LazyVim's own <C-hjkl> window maps step aside.
local function nav(dir)
  return function()
    require("tuios-nvim-navigator").navigate(dir)
  end
end

return {
  "Tim4c/tuios-nvim-navigator",
  cond = vim.env.TUIOS_ENV == "1",
  -- Must load before the first <C-h>: until setup() sends "active", tuios
  -- keeps the key and moves panes itself.
  lazy = false,
  keys = {
    { "<C-h>", nav("left"), mode = { "n", "t", "v" }, desc = "tuios: focus left" },
    { "<C-j>", nav("down"), mode = { "n", "t", "v" }, desc = "tuios: focus down" },
    { "<C-k>", nav("up"), mode = { "n", "t", "v" }, desc = "tuios: focus up" },
    { "<C-l>", nav("right"), mode = { "n", "t", "v" }, desc = "tuios: focus right" },
  },
  opts = {
    keymaps = { left = "<C-h>", down = "<C-j>", up = "<C-k>", right = "<C-l>" },
    modes = { "n", "t", "v" },
  },
}
