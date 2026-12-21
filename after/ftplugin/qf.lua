local cmd = vim.cmd
local fn = vim.fn
local keymap_set = vim.keymap.set
local buf = vim.api.nvim_get_current_buf()

local function enter_and_close()
  cmd.cc(fn.line("."))
  cmd.cclose()
end

keymap_set("n", { "<cr>", "o" }, enter_and_close, { buf = buf })
keymap_set("n", { "q", "<esc>" }, cmd.cclose, { buf = buf })
