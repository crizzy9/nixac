-- Inside a Rex pane, <C-h/j/k/l> move between nvim splits and, at a split
-- edge, hand over to Rex, which moves to the neighbouring pane.
--
-- The Rex side is home/shell/rex/init.lua. Rex can't see nvim behind atuin's
-- pty-proxy (the same problem vim-tmux-navigator.lua describes for tmux), so
-- while nvim runs it writes a marker named after its pane ($REX_BLOCK). Rex
-- finds the marker and lets the key through to nvim. In any other pane, Rex
-- moves focus itself.
--
-- Off when tmux or tuios runs inside Rex: their navigators own the keys there.
-- Loaded from config/keymaps.lua, so it runs after LazyVim's own <C-hjkl>.
local block = vim.env.REX_BLOCK
if block == nil or block == "" or vim.env.TMUX ~= nil or vim.env.TUIOS_ENV == "1" then
  return
end

local rex = vim.env.REX_BIN_DIR and (vim.env.REX_BIN_DIR .. "/rex") or "rex"
local dir = vim.fn.expand("~/.cache/rex/nvim-panes")
local marker = dir .. "/" .. (block:gsub("^block:", ""):gsub("[^%w%-]", "_"))
local pid = tostring(vim.fn.getpid())

local function mark(on)
  pcall(function()
    if on then
      vim.fn.mkdir(dir, "p")
      vim.fn.writefile({ pid }, marker)
    elseif vim.fn.filereadable(marker) == 1 and vim.fn.readfile(marker)[1] == pid then
      os.remove(marker)
    end
  end)
end

mark(true)

local group = vim.api.nvim_create_augroup("rex_navigator", { clear = true })
vim.api.nvim_create_autocmd("VimResume", {
  group = group,
  callback = function()
    mark(true)
  end,
})
-- Must clear on exit and suspend, or the shell that follows loses its
-- ctrl+h/j/k/l pane moves. (Rex also drops a marker whose nvim has died.)
vim.api.nvim_create_autocmd({ "VimLeavePre", "VimSuspend" }, {
  group = group,
  callback = function()
    mark(false)
  end,
})

local wincmd = { left = "h", down = "j", up = "k", right = "l" }

local function navigate(direction)
  return function()
    local before = vim.api.nvim_get_current_win()
    vim.cmd.wincmd(wincmd[direction])
    if vim.api.nvim_get_current_win() == before then
      vim.system({ rex, "focus", direction })
    end
  end
end

local keys = { left = "<C-h>", down = "<C-j>", up = "<C-k>", right = "<C-l>" }
for direction, key in pairs(keys) do
  vim.keymap.set({ "n", "t", "v" }, key, navigate(direction), { desc = "Rex: focus " .. direction })
end
vim.keymap.set({ "n", "t", "v" }, "<C-\\>", "<cmd>wincmd p<cr>", { desc = "Previous window" })
