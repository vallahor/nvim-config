local bo = vim.bo
local o = vim.o
local cmd = vim.cmd
local normal = cmd.normal

local keymap_set = vim.keymap.set
local nvim_buf_line_count = vim.api.nvim_buf_line_count
local line = vim.fn.line
local string_format = string.format

local move_direction_down = 1
local move_direction_up = 2

local function move_lines(direction)
  if not bo.modifiable then
    return
  end

  local vstart = line("v")
  local vend = line(".")
  if vstart > vend then
    vstart, vend = vend, vstart
  end

  if
    direction == move_direction_down and vend >= nvim_buf_line_count(0)
    or direction == move_direction_up and vstart <= 1
  then
    return
  end

  normal({ "\27", bang = true })
  cmd(string_format("%d,%dm %d", vstart, vend, direction == move_direction_down and vend + 1 or vstart - 2))

  local saved_ei = o.eventignore
  o.eventignore = saved_ei == "" and "ModeChanged" or (saved_ei .. ",ModeChanged")
  local ok, err = pcall(normal, { "gv=", bang = true })
  o.eventignore = saved_ei
  if not ok then
    error(err)
  end

  normal({ "gv", bang = true })
end

keymap_set("x", "<Down>", function()
  move_lines(move_direction_down)
end, { silent = true })
keymap_set("x", "<Up>", function()
  move_lines(move_direction_up)
end, { silent = true })
