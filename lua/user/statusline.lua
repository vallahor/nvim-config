local bo = vim.bo
local b = vim.b

local nvim_get_current_win = vim.api.nvim_get_current_win
local nvim_win_get_buf = vim.api.nvim_win_get_buf
local nvim_win_get_config = vim.api.nvim_win_get_config
local nvim_win_is_valid = vim.api.nvim_win_is_valid
local nvim_tabpage_list_wins = vim.api.nvim_tabpage_list_wins
local nvim_list_wins = vim.api.nvim_list_wins
local nvim_get_mode = vim.api.nvim_get_mode
local nvim_buf_get_name = vim.api.nvim_buf_get_name
local nvim_buf_is_valid = vim.api.nvim_buf_is_valid
local nvim_create_augroup = vim.api.nvim_create_augroup
local nvim_create_autocmd = vim.api.nvim_create_autocmd
local nvim_replace_termcodes = vim.api.nvim_replace_termcodes
local nvim_set_hl = vim.api.nvim_set_hl
local nvim_set_option_value = vim.api.nvim_set_option_value
local fnamemodify = vim.fn.fnamemodify
local string_gsub = string.gsub

local CTRL_S = nvim_replace_termcodes("<C-S>", true, true, true)
local CTRL_V = nvim_replace_termcodes("<C-V>", true, true, true)

local function set_highlights()
  nvim_set_hl(0, "StatuslineModeNormal", { link = "Cursor" })
  nvim_set_hl(0, "StatuslineModeInsert", { fg = "#121112", bg = "#b1314c" })
  nvim_set_hl(0, "StatuslineModeVisual", { fg = "NONE", bg = "#471A37" })
  nvim_set_hl(0, "StatuslineModeReplace", { link = "DiffDelete" })
  nvim_set_hl(0, "StatuslineModeCommand", { link = "DiffText" })
  nvim_set_hl(0, "StatuslineModeOther", { link = "IncSearch" })
end

set_highlights()

local function make_mode(short, hl)
  return {
    left = hl .. " " .. short .. " %#StatusLineNC# %<",
    right = " " .. hl .. " L%l/%L C%c ",
  }
end

local UNKNOWN_MODE = make_mode("U", "%#StatuslineModeOther#")
local INACTIVE_MODE = make_mode("-", "%#StatuslineModeNormal#")

local disabled_filetypes = {
  NvimTree = true,
  ["neo-tree"] = true,
  SidebarNvim = true,
}

local modes = {
  ["n"] = make_mode("N", "%#StatuslineModeNormal#"),
  ["v"] = make_mode("V", "%#StatuslineModeVisual#"),
  ["V"] = make_mode("L", "%#StatuslineModeVisual#"),
  [CTRL_V] = make_mode("B", "%#StatuslineModeVisual#"),
  ["s"] = make_mode("S", "%#StatuslineModeVisual#"),
  ["S"] = make_mode("S-L", "%#StatuslineModeVisual#"),
  [CTRL_S] = make_mode("S-B", "%#StatuslineModeVisual#"),
  ["i"] = make_mode("I", "%#StatuslineModeInsert#"),
  ["R"] = make_mode("R", "%#StatuslineModeReplace#"),
  ["c"] = make_mode("C", "%#StatuslineModeNormal#"),
  ["r"] = make_mode("P", "%#StatuslineModeOther#"),
  ["!"] = make_mode("!", "%#StatuslineModeOther#"),
  ["t"] = make_mode("T", "%#StatuslineModeOther#"),
  ["no"] = make_mode("O", "%#StatuslineModeOther#"),
}

---@type table<integer, string>
local buf_middle_cache = {}
---@type table<integer, string>
local win_stl_cache = {}
---@type integer?
local active_win = nil
---@type integer?
local synced_win = nil
local current_mode = nvim_get_mode().mode
local synced_mode = nil

local function escape_stl(s)
  return (string_gsub(s, "%%", "%%%%"))
end

local function build_buf_middle(buf)
  local filename
  if bo[buf].buftype == "terminal" then
    filename = "%t"
  else
    local fname = fnamemodify(nvim_buf_get_name(buf), ":.")
    if fname ~= "" then
      fname = escape_stl((string_gsub(fname, "\\", "/")))
      filename = fname .. " %m%r"
    else
      filename = "%m%r"
    end
  end

  local ft = bo[buf].filetype
  if ft ~= "" then
    ft = escape_stl(ft)
  end

  local middle = filename .. "%=%#StatusLineNC# %S  " .. ft
  buf_middle_cache[buf] = middle
  return middle
end

local function set_win_stl(win, stl)
  if win_stl_cache[win] == stl then
    return
  end
  win_stl_cache[win] = stl
  nvim_set_option_value("statusline", stl, { win = win })
end

local function update_win(win, is_active)
  if not nvim_win_is_valid(win) or nvim_win_get_config(win).relative ~= "" then
    return
  end

  local buf = nvim_win_get_buf(win)
  if b[buf].statusline_disable then
    set_win_stl(win, "%=")
  else
    local middle = buf_middle_cache[buf] or build_buf_middle(buf)
    local m = is_active and (modes[current_mode] or modes[current_mode:sub(1, 1)] or UNKNOWN_MODE) or INACTIVE_MODE
    set_win_stl(win, m.left .. middle .. m.right)
  end

  if is_active then
    synced_win = win
    synced_mode = current_mode
  elseif win == synced_win then
    synced_win = nil
  end
end

local function update_buf_wins(buf)
  if not nvim_buf_is_valid(buf) then
    return
  end
  build_buf_middle(buf)
  local cur = nvim_get_current_win()
  for _, win in ipairs(nvim_tabpage_list_wins(0)) do
    if nvim_win_is_valid(win) and nvim_win_get_buf(win) == buf then
      update_win(win, win == cur)
    end
  end
end

local function refresh_tab_wins()
  local cur = nvim_get_current_win()
  active_win = cur
  current_mode = nvim_get_mode().mode
  for _, win in ipairs(nvim_tabpage_list_wins(0)) do
    update_win(win, win == cur)
  end
end

local group = nvim_create_augroup("StatusLine", { clear = true })

nvim_create_autocmd("ColorScheme", {
  group = group,
  callback = set_highlights,
})

nvim_create_autocmd("ModeChanged", {
  group = group,
  callback = function()
    local new_mode = vim.v.event.new_mode or nvim_get_mode().mode
    local cur = nvim_get_current_win()
    if cur == synced_win and new_mode == synced_mode then
      return
    end
    current_mode = new_mode
    active_win = cur
    update_win(cur, true)
  end,
})

nvim_create_autocmd("SafeState", {
  group = group,
  callback = function()
    local cur = nvim_get_current_win()
    local mode = nvim_get_mode().mode
    if cur == synced_win and mode == synced_mode then
      return
    end
    local prev = active_win
    active_win = cur
    current_mode = mode
    if prev and prev ~= cur then
      update_win(prev, false)
    end
    update_win(cur, true)
  end,
})

nvim_create_autocmd("WinEnter", {
  group = group,
  callback = function()
    local prev = active_win
    local cur = nvim_get_current_win()
    active_win = cur
    current_mode = nvim_get_mode().mode
    if prev and prev ~= cur then
      update_win(prev, false)
    end
    update_win(cur, true)
  end,
})

nvim_create_autocmd("WinLeave", {
  group = group,
  callback = function()
    local win = nvim_get_current_win()
    update_win(win, false)
  end,
})

nvim_create_autocmd("TabEnter", {
  group = group,
  callback = refresh_tab_wins,
})

nvim_create_autocmd({ "BufEnter", "BufWinEnter", "BufFilePost", "TermOpen" }, {
  group = group,
  callback = function(ev)
    current_mode = nvim_get_mode().mode
    update_buf_wins(ev.buf)
  end,
})

nvim_create_autocmd("FileType", {
  group = group,
  callback = function(ev)
    b[ev.buf].statusline_disable = disabled_filetypes[ev.match] or nil
    update_buf_wins(ev.buf)
  end,
})

nvim_create_autocmd("DirChanged", {
  group = group,
  callback = function()
    buf_middle_cache = {}
    refresh_tab_wins()
  end,
})

nvim_create_autocmd("BufWipeout", {
  group = group,
  callback = function(ev)
    buf_middle_cache[ev.buf] = nil
  end,
})

nvim_create_autocmd("WinClosed", {
  group = group,
  callback = function(ev)
    local win = tonumber(ev.match)
    if win then
      win_stl_cache[win] = nil
      if active_win == win then
        active_win = nil
      end
      if synced_win == win then
        synced_win = nil
      end
    end
  end,
})

vim.o.statusline = "%="

local cur = nvim_get_current_win()
active_win = cur
for _, win in ipairs(nvim_list_wins()) do
  update_win(win, win == cur)
end
