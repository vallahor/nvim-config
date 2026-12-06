local v = vim.v
local cmd = vim.cmd
local treesitter = vim.treesitter

local keymap_set = vim.keymap.set
local normal = cmd.normal
local nvim_create_augroup = vim.api.nvim_create_augroup
local nvim_create_autocmd = vim.api.nvim_create_autocmd
local nvim_get_mode = vim.api.nvim_get_mode
local nvim_feedkeys = vim.api.nvim_feedkeys
local nvim_win_set_cursor = vim.api.nvim_win_set_cursor
local nvim_get_current_line = vim.api.nvim_get_current_line
local nvim_win_get_cursor = vim.api.nvim_win_get_cursor

local get_col = vim.fn.col
local setpos = vim.fn.setpos
local line = vim.fn.line

local get_parser = treesitter.get_parser
local ts_select = treesitter.select

---@type { [1]: integer, [2]: integer, [3]: integer, [4]: integer }[]
local stack = {}
local restoring = false

local function decrement_selection()
  local m = nvim_get_mode().mode
  if not (m == "v" or m == "V" or m == "\x16") then
    return
  end

  local range = stack[#stack]
  stack[#stack] = nil

  if #stack == 0 then
    nvim_feedkeys("\27", "nx", true)
    if range ~= nil then
      nvim_win_set_cursor(0, { range[1], range[2] - 1 })
    end
    return
  end

  restoring = true
  normal({ "v\27", bang = true })
  setpos("'<", { 0, range[1], range[2], 0 })
  setpos("'>", { 0, range[3], range[4], 0 })
  normal({ "gv", bang = true })
  restoring = false
end

local function increment_selection()
  if not get_parser(nil, nil, { error = false }) then
    return
  end

  if nvim_get_mode().mode ~= "v" then
    stack = {}
  end

  if #stack == 0 then
    local line_str = nvim_get_current_line()
    local cur = nvim_win_get_cursor(0)
    local row, col = cur[1], cur[2]
    local char = line_str:sub(col + 1, col + 1)
    if char:match("%w") ~= nil then
      normal({ "v", bang = true })
      normal("iw")
      stack[1] = { row, col + 1, row, col + 1 }
      return
    end
  end

  local vline, vcol = line("v"), get_col("v")
  local cline, ccol = line("."), get_col(".")

  restoring = true
  ts_select("parent", v.count1)
  restoring = false

  if #stack == 0 or line("v") ~= vline or get_col("v") ~= vcol or line(".") ~= cline or get_col(".") ~= ccol then
    stack[#stack + 1] = { vline, vcol, cline, ccol }
  end
end

local group = nvim_create_augroup("IncrementSelect", { clear = true })
nvim_create_autocmd("ModeChanged", {
  group = group,
  pattern = "[vV\x16]*:[^vV\x16]*",
  callback = function()
    if not restoring then
      stack = {}
    end
  end,
})

keymap_set({ "n", "x", "o" }, "M", decrement_selection)
keymap_set({ "n", "x", "o" }, "m", increment_selection)
