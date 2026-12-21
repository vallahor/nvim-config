local cmd = vim.cmd
local opt = vim.opt
local fn = vim.fn

local keymap_set = vim.keymap.set
local resize = cmd.resize
local wincmd = cmd.wincmd
local normal = cmd.normal

local nohl = cmd.nohl

local nvim_list_wins = vim.api.nvim_list_wins
local nvim_win_get_config = vim.api.nvim_win_get_config
local nvim_win_close = vim.api.nvim_win_close

local function snippet_stop()
  if package.loaded["vim.snippet"] then
    vim.snippet.stop()
  end
end

local function esc_normal_mode()
  local wins = nvim_list_wins()
  for i = 1, #wins do
    local win = wins[i]
    if #nvim_win_get_config(win).relative > 0 then
      nvim_win_close(win, false)
    end
  end
  snippet_stop()
  nohl()
  normal({ "", bang = true })
end

keymap_set("n", "<esc>", esc_normal_mode)

local default_gcc = fn.maparg("gcc", "n", false, true).callback
if default_gcc then
  pcall(vim.keymap.del, "n", "gcc")
  keymap_set("n", "gc", default_gcc, { expr = true, silent = true, desc = "Toggle comment line" })
end

keymap_set({ "i", "s" }, "<esc>", function()
  snippet_stop()
  return "<esc>"
end, { expr = true })

-- vim.keymap.set("i", "<s-enter>", "<c-o>O") -- new line up
-- vim.keymap.set("i", "<c-enter>", "<c-o>o") -- new line down

keymap_set({ "n", "v" }, "<s-s>", function()
  cmd.write({ bang = true, mods = { silent = true } })
end) -- save file

keymap_set("n", "\\", cmd.close) -- close current window
keymap_set("n", "|", cmd.vsplit) -- split vertical window
keymap_set("n", "_", cmd.split) -- split horizontal window

-- resize windows
keymap_set("n", "<c-=>", function()
  wincmd({ "=", mods = { silent = true } })
end) -- resize all windows

keymap_set("n", "<c-6>", function()
  resize({ "+2", mods = { vertical = true } })
end) -- make the window bigger vertically
keymap_set("n", "<c-4>", function()
  resize({ "-2", mods = { vertical = true } })
end) -- make the window smaller vertically
keymap_set("n", "<c-8>", function()
  resize({ "+2", mods = { horizontal = true } })
end) -- make the window bigger  horizontally
keymap_set("n", "<c-5>", function()
  resize({ "-2", mods = { horizontal = true } })
end) -- make the window smaller horizontally

local function _wincmd(dir)
  wincmd({ dir, mods = { silent = true } })
end

keymap_set("n", "<left>", function()
  _wincmd("h")
end) -- move to window left
keymap_set("n", "<down>", function()
  _wincmd("j")
end) -- move to window down
keymap_set("n", "<up>", function()
  _wincmd("k")
end) -- move to window up
keymap_set("n", "<right>", function()
  _wincmd("l")
end) -- move to window right

keymap_set("n", "<cr>", "<nop>")

keymap_set({ "n", "v" }, "<PageUp>", "<c-u>") -- page up
keymap_set({ "n", "v" }, "<PageDown>", "<c-d>") -- page down

keymap_set("i", "<PageUp>", "<nop>") -- page up
keymap_set("i", "<PageDown>", "<nop>") -- page down

keymap_set({ "i", "c" }, "<c-v>", [[<c-r>+]]) -- paste to command line mode

keymap_set("v", "v", "V") -- visual line mode

keymap_set("c", "<c-bs>", "<c-w>") -- delete previous word (cmd)
-- Zellij reports Option+Backspace as Alt+Backspace; handle it explicitly so
-- Neovim does not interpret the sequence as command-line cancellation.
keymap_set("c", "<m-bs>", "<c-w>")

keymap_set("n", "x", '"_x') -- delete current char without copying
keymap_set("n", "<c-d>", '"_dd') -- delete line without copying
keymap_set("v", "x", '"_d') -- delete char in visual mode without copying
keymap_set({ "n", "v" }, "c", '"_c') -- change verb without copying

keymap_set("n", "dx", '"_d') -- delete without copying to register @check working ok with default timeoutlen

keymap_set("n", "*", function()
  fn.setreg("/", "\\<" .. fn.expand("<cword>") .. "\\>")
  opt.hlsearch = true
end)
keymap_set("x", "*", function()
  local mode = vim.api.nvim_get_mode().mode
  local lines = fn.getregion(fn.getpos("v"), fn.getpos("."), { type = mode })
  if #lines == 0 then
    return
  end
  local pattern = "\\V" .. fn.escape(table.concat(lines, "\n"), "\\/"):gsub("\n", "\\n")
  fn.setreg("/", pattern)
  opt.hlsearch = true
  vim.api.nvim_feedkeys("\27", "nx", false)
end) -- highlight all occurrences of the current selection

-- go to beginning of the line function like DOOM Emacs
local function beginning_of_the_line()
  local old_pos = fn.col(".")
  normal("^")
  if old_pos == fn.col(".") then
    fn.setpos(".", { 0, fn.line("."), 0, 0 })
  end
end

keymap_set("i", "<home>", beginning_of_the_line) -- go to beginning of the line
keymap_set({ "n", "v" }, "(", beginning_of_the_line) -- go to beginning of the line
keymap_set("n", ")", "$") -- go to end of line
keymap_set("v", ")", "$h") -- go to end of line (for some reason it's goes to wrong place in visual mode)

-- duplicate line and lines
keymap_set("n", "<c-c>", function()
  normal('"0yy"0p')
end) -- duplicate line down
keymap_set("v", "<c-c>", function()
  normal('"0y"0Pgv')
end) -- like sublime duplicate line

-- duplicate and comment
keymap_set("n", "<c-s-c>", function()
  normal('"0yygc"0p')
end)
keymap_set("v", "<c-s-c>", function()
  normal('gcgv"0y"0Pgvgc')
end)

keymap_set("n", "<f4>", function()
  cmd.edit("$MYVIMRC")
end) -- open config file (vimrc or init.lua)
keymap_set("n", "<f5>", function()
  cmd.source("%")
end) -- execute current file (vim or lua)
keymap_set("n", "<f8>", function()
  cmd.edit("~/.config/ghostty/config")
end) -- open ghostty config file (vimrc or init.lua)
keymap_set("n", "<f11>", function()
  vim.notify("Words: " .. fn.wordcount().words)
end) -- Count words of the current buffer

keymap_set("n", "`", "<C-^>") -- back to last buffer

keymap_set("n", "<f1>", cmd.Inspect) -- inspect current token treesitter
keymap_set("n", "<f3>", cmd.InspectTree) -- inspect current token treesitter

-- when it's not in lsp
keymap_set("n", "K", "<nop>")

keymap_set({ "n", "x" }, "[", function()
  vim.diagnostic.jump({ count = -1 })
end, { nowait = true, silent = true })
keymap_set({ "n", "x" }, "]", function()
  vim.diagnostic.jump({ count = 1 })
end, { nowait = true, silent = true })

-- -- add undo capabilities in insert mode
-- keymap_set("i", "<space>", "<c-g>u<space>")
-- keymap_set("i", "<enter>", "<c-g>u<enter>")
-- keymap_set("i", "<tab>", "<c-g>u<tab>")
-- keymap_set("i", "<bs>", "<c-g>u<bs>")
-- keymap_set("i", "<c-bs>", "<c-g>u<c-bs>")
-- keymap_set("i", "[", "[<c-g>u")
-- keymap_set("i", "{", "{<c-g>u")
-- keymap_set("i", "(", "(<c-g>u")
-- keymap_set("i", "]", "]<c-g>u")
-- keymap_set("i", "}", "}<c-g>u")
-- keymap_set("i", ")", ")<c-g>u")
-- keymap_set("i", ",", ",<c-g>u")
-- keymap_set("i", ".", ".<c-g>u")

-- visual mode - paste without copying
keymap_set({ "v", "x" }, "p", "P")

-- Open mini.pick buffer selection if not do this.
keymap_set("n", "<c-i>", "<c-i>")

keymap_set("n", "<", "<<", { nowait = true, remap = true }) -- indent left
keymap_set("n", ">", ">>", { nowait = true, remap = true }) -- indent right

-- close the neighbor window / swap buffers with the neighbor window
-- (modules are required on first use to keep startup lean)
local function lazy(mod, name)
  return function()
    require(mod)[name]()
  end
end

keymap_set({ "n", "v" }, "<c-left>", lazy("user.close_other_window", "left"))
keymap_set({ "n", "v" }, "<c-down>", lazy("user.close_other_window", "down"))
keymap_set({ "n", "v" }, "<c-up>", lazy("user.close_other_window", "up"))
keymap_set({ "n", "v" }, "<c-right>", lazy("user.close_other_window", "right"))

keymap_set({ "n", "v" }, "<s-left>", lazy("user.swap_buffer", "left"))
keymap_set({ "n", "v" }, "<s-down>", lazy("user.swap_buffer", "down"))
keymap_set({ "n", "v" }, "<s-up>", lazy("user.swap_buffer", "up"))
keymap_set({ "n", "v" }, "<s-right>", lazy("user.swap_buffer", "right"))
keymap_set({ "n", "x", "o" }, "M", lazy("user.increment_select", "decrement"))
keymap_set({ "n", "x", "o" }, "m", lazy("user.increment_select", "increment"))
keymap_set("x", "<Down>", lazy("user.move_lines", "down"), { silent = true })
keymap_set("x", "<Up>", lazy("user.move_lines", "up"), { silent = true })

keymap_set({ "v", "x" }, "<", function()
  normal({ "<gv", bang = true })
end, { nowait = true })

keymap_set({ "v", "x" }, ">", function()
  normal({ ">gv", bang = true })
end, { nowait = true })
