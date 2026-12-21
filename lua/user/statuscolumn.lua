local bo = vim.bo
local g = vim.g
local v = vim.v
local nvim_create_augroup = vim.api.nvim_create_augroup
local nvim_create_autocmd = vim.api.nvim_create_autocmd
local nvim_create_namespace = vim.api.nvim_create_namespace
local nvim_get_current_win = vim.api.nvim_get_current_win
local nvim_get_option_value = vim.api.nvim_get_option_value
local nvim_list_wins = vim.api.nvim_list_wins
local nvim_set_decoration_provider = vim.api.nvim_set_decoration_provider
local nvim_set_hl = vim.api.nvim_set_hl
local nvim_set_option_value = vim.api.nvim_set_option_value
local nvim_win_get_buf = vim.api.nvim_win_get_buf
local nvim_win_get_config = vim.api.nvim_win_get_config
local nvim_win_is_valid = vim.api.nvim_win_is_valid
local getpos = vim.fn.getpos
local win_findbuf = vim.fn.win_findbuf

local augroup = nvim_create_augroup("StatusColumn", { clear = true })
local ns = nvim_create_namespace("StatusColumnVisual")

local STC_NORMAL = "%l "
local STC_VISUAL = "%!v:lua.StatusColumn()"
local STC_VISUAL_CURSOR = "%#CursorVisualNr#%l "
local STC_VISUAL_LINE = "%#VisualNr#%l "

local PLAIN_FILETYPES = {
  help = true,
  text = true,
  man = true,
}

---@type table<integer, boolean?>
local plain_wins = {}
---@type table<integer, boolean?>
local visual_stc_wins = {}

local visual_win = nil
local visual_mode = nil
local visual_start = 0
local visual_end = 0
local provider_active = false

local function set_highlights()
  nvim_set_hl(0, "CursorVisualNr", { fg = "#a1495c", bg = "#2d1524" })
  nvim_set_hl(0, "VisualNr", { fg = "#493441", bg = "#2d1524" })
end

set_highlights()

local function update_visual_bounds()
  local p1 = getpos("v")
  local p2 = getpos(".")
  local s, s_col, s_off = p1[2], p1[3], p1[4]
  local e, e_col, e_off = p2[2], p2[3], p2[4]

  if s > e or (s == e and (s_col > e_col or (s_col == e_col and s_off > e_off))) then
    s, s_col, s_off, e, e_col, e_off = e, e_col, e_off, s, s_col, s_off
  end

  if visual_mode == "v" then
    if s_col > 1 or s_off > 0 then
      s = s + 1
    end
  elseif visual_mode == "\22" then
    if not ((s_col == 1 and s_off == 0) or (e_col == 1 and e_off == 0)) then
      visual_start = 1
      visual_end = 0
      return
    end
  end

  visual_start = s
  visual_end = e
end

local provider_callbacks = {
  on_win = function(_, win)
    if win == visual_win and win == nvim_get_current_win() then
      update_visual_bounds()
    end
    return false
  end,
}

local function set_provider(enabled)
  if provider_active == enabled then
    return
  end
  provider_active = enabled
  nvim_set_decoration_provider(ns, enabled and provider_callbacks or {})
end

-- Clear any provider left over from an earlier reload
nvim_set_decoration_provider(ns, {})

local function leave_visual()
  local prev = visual_win
  if not prev then
    return
  end
  visual_win = nil
  visual_mode = nil
  visual_start = 0
  visual_end = 0
  set_provider(false)

  if visual_stc_wins[prev] then
    visual_stc_wins[prev] = nil
    if nvim_win_is_valid(prev) and nvim_get_option_value("statuscolumn", { win = prev }) == STC_VISUAL then
      nvim_set_option_value("statuscolumn", STC_NORMAL, { scope = "local", win = prev })
    end
  end
end

---@param win integer
---@param mode string
local function enter_visual(win, mode)
  if #nvim_win_get_config(win).relative > 0 then
    leave_visual()
    return
  end

  if visual_win and visual_win ~= win then
    leave_visual()
  end

  visual_mode = mode
  update_visual_bounds()
  if visual_win == win then
    return
  end

  visual_win = win
  set_provider(true)

  if nvim_win_is_valid(win) and nvim_get_option_value("statuscolumn", { win = win }) == STC_NORMAL then
    visual_stc_wins[win] = true
    nvim_set_option_value("statuscolumn", STC_VISUAL, { scope = "local", win = win })
  end
end

function _G.StatusColumn()
  if v.virtnum ~= 0 then
    return STC_NORMAL
  end

  if not visual_win or g.statusline_winid ~= visual_win then
    return STC_NORMAL
  end

  local lnum = v.lnum
  if lnum >= visual_start and lnum <= visual_end then
    return v.relnum == 0 and STC_VISUAL_CURSOR or STC_VISUAL_LINE
  end

  return STC_NORMAL
end

---@param win integer
local function apply_plain_win(win)
  visual_stc_wins[win] = nil
  plain_wins[win] = true
  nvim_set_option_value("statuscolumn", "", { scope = "local", win = win })
  nvim_set_option_value("number", true, { scope = "local", win = win })
  nvim_set_option_value("relativenumber", false, { scope = "local", win = win })
end

---@param win integer
local function restore_code_win(win)
  plain_wins[win] = nil
  local is_visual = visual_win == win
  local stc = is_visual and STC_VISUAL or STC_NORMAL
  visual_stc_wins[win] = is_visual or nil
  nvim_set_option_value("statuscolumn", stc, { scope = "local", win = win })
  nvim_set_option_value("number", false, { scope = "local", win = win })
  nvim_set_option_value("relativenumber", true, { scope = "local", win = win })
end

---@param win integer
---@param buf integer
local function sync_win(win, buf)
  if not nvim_win_is_valid(win) or #nvim_win_get_config(win).relative > 0 then
    return
  end

  if PLAIN_FILETYPES[bo[buf].filetype] then
    if not plain_wins[win] then
      apply_plain_win(win)
    end
  elseif plain_wins[win] then
    restore_code_win(win)
  end
end

nvim_create_autocmd("ColorScheme", {
  group = augroup,
  callback = set_highlights,
})

nvim_create_autocmd("ModeChanged", {
  group = augroup,
  pattern = { "*:[vV\22]", "[vV\22]:*" },
  callback = function()
    local m = v.event.new_mode
    if m == "v" or m == "V" or m == "\22" then
      enter_visual(nvim_get_current_win(), m)
    else
      leave_visual()
    end
  end,
})

nvim_create_autocmd("WinLeave", {
  group = augroup,
  callback = leave_visual,
})

nvim_create_autocmd({ "FileType", "BufWinEnter" }, {
  group = augroup,
  callback = function(args)
    local wins = win_findbuf(args.buf)
    for i = 1, #wins do
      sync_win(wins[i], args.buf)
    end
  end,
})

nvim_create_autocmd("WinNew", {
  group = augroup,
  callback = function()
    local win = nvim_get_current_win()
    sync_win(win, nvim_win_get_buf(win))
  end,
})

nvim_create_autocmd("WinClosed", {
  group = augroup,
  callback = function(ev)
    local win = tonumber(ev.match)
    if win then
      if visual_win == win then
        leave_visual()
      end
      plain_wins[win] = nil
      visual_stc_wins[win] = nil
    end
  end,
})

vim.o.statuscolumn = STC_NORMAL

local wins = nvim_list_wins()
for i = 1, #wins do
  local win = wins[i]
  sync_win(win, nvim_win_get_buf(win))
end
