local bo = vim.bo
local cmd = vim.cmd
local schedule = vim.schedule
local redraw = cmd.redraw

local nvim_create_augroup = vim.api.nvim_create_augroup
local nvim_create_autocmd = vim.api.nvim_create_autocmd
local nvim_get_current_win = vim.api.nvim_get_current_win
local nvim_get_option_value = vim.api.nvim_get_option_value
local nvim_set_hl = vim.api.nvim_set_hl
local nvim_set_option_value = vim.api.nvim_set_option_value
local nvim_tabpage_list_wins = vim.api.nvim_tabpage_list_wins
local nvim_win_get_buf = vim.api.nvim_win_get_buf
local nvim_win_get_config = vim.api.nvim_win_get_config
local nvim_win_is_valid = vim.api.nvim_win_is_valid

local string_find = string.find
local string_gmatch = string.gmatch
local table_concat = table.concat

local augroup = nvim_create_augroup("CursorLine", { clear = true })

local function set_highlights()
  -- Better highlight
  -- https://coolors.co/gradient-palette/291c28-1e141d?number=7
  nvim_set_hl(0, "CursorHidden", { blend = 100, bg = "#121112" })
  nvim_set_hl(0, "CursorLineInactive", { bg = "#20151F" })
  nvim_set_hl(0, "CursorLineNrInactive", { fg = "#a1495c", bg = "#20151F" })
end

set_highlights()

local guicursor_default = vim.g.user_guicursor_default
local guicursor_hidden = vim.g.user_guicursor_hidden
local CL_INACTIVE = "CursorLine:CursorLineInactive"
local CLNR_INACTIVE = "CursorLineNr:CursorLineNrInactive"
local INACTIVE_HL = CL_INACTIVE .. "," .. CLNR_INACTIVE

local ignore_file_types = { NvimTree = true }

---@type table<integer, boolean?>
local dimmed_wins = {}
---@type table<integer, { cl: string?, clnr: string? }?>
local saved_orig_hl = {}

local current_guicursor = nil
---@param val string?
---@return boolean
local function set_guicursor(val)
  if val and current_guicursor ~= val then
    current_guicursor = val
    nvim_set_option_value("guicursor", val, {})
    return true
  end
  return false
end

set_guicursor(guicursor_default)

---@param win integer
---@param is_active boolean
local function set_win_cursorline(win, is_active)
  if not nvim_win_is_valid(win) or #nvim_win_get_config(win).relative > 0 then
    return
  end

  local winhl = nvim_get_option_value("winhighlight", { scope = "local", win = win })

  if is_active then
    if winhl == "" then
      dimmed_wins[win] = nil
      saved_orig_hl[win] = nil
      return
    end

    local saved = saved_orig_hl[win]
    if winhl == INACTIVE_HL and not saved then
      dimmed_wins[win] = nil
      nvim_set_option_value("winhighlight", "", { scope = "local", win = win })
      return
    end

    if
      not string_find(winhl, "CursorLineInactive", 1, true)
      and not string_find(winhl, "CursorLineNrInactive", 1, true)
    then
      dimmed_wins[win] = nil
      saved_orig_hl[win] = nil
      return
    end

    local parts = {}
    for entry in string_gmatch(winhl, "[^,]+") do
      local key = entry:match("^([^:]+):")
      if key ~= "CursorLine" and key ~= "CursorLineNr" then
        parts[#parts + 1] = entry
      end
    end

    if saved then
      if saved.cl then
        parts[#parts + 1] = saved.cl
      end
      if saved.clnr then
        parts[#parts + 1] = saved.clnr
      end
    end

    dimmed_wins[win] = nil
    saved_orig_hl[win] = nil

    local new_winhl = table_concat(parts, ",")
    if new_winhl ~= winhl then
      nvim_set_option_value("winhighlight", new_winhl, { scope = "local", win = win })
    end
    return
  end

  -- Inactive window: dim CursorLine/CursorLineNr while preserving other entries.
  if winhl == "" then
    dimmed_wins[win] = true
    saved_orig_hl[win] = nil
    nvim_set_option_value("winhighlight", INACTIVE_HL, { scope = "local", win = win })
    return
  end

  if winhl == INACTIVE_HL then
    dimmed_wins[win] = true
    return
  end

  local parts = {}
  local orig_cl = nil
  local orig_clnr = nil
  local capture_orig = not dimmed_wins[win]

  for entry in string_gmatch(winhl, "[^,]+") do
    local key, val = entry:match("^([^:]+):(.+)$")
    if key == "CursorLine" then
      if capture_orig and val ~= "CursorLine" and val ~= "CursorLineInactive" then
        orig_cl = entry
      end
    elseif key == "CursorLineNr" then
      if capture_orig and val ~= "CursorLineNr" and val ~= "CursorLineNrInactive" then
        orig_clnr = entry
      end
    else
      parts[#parts + 1] = entry
    end
  end

  if capture_orig then
    if orig_cl or orig_clnr then
      saved_orig_hl[win] = { cl = orig_cl, clnr = orig_clnr }
    else
      saved_orig_hl[win] = nil
    end
  end

  parts[#parts + 1] = CL_INACTIVE
  parts[#parts + 1] = CLNR_INACTIVE
  dimmed_wins[win] = true

  local new_winhl = table_concat(parts, ",")
  if new_winhl ~= winhl then
    nvim_set_option_value("winhighlight", new_winhl, { scope = "local", win = win })
  end
end

local cmdline_active = false

local function dim_all_windows()
  local wins = nvim_tabpage_list_wins(0)
  for i = 1, #wins do
    set_win_cursorline(wins[i], false)
  end
end

---@param skip_guicursor boolean?
---@return boolean guicursor_changed
local function update_window_cursors(skip_guicursor)
  if cmdline_active then
    dim_all_windows()
    return false
  end

  local current_win = nvim_get_current_win()
  local wins = nvim_tabpage_list_wins(0)

  for i = 1, #wins do
    local win = wins[i]
    set_win_cursorline(win, win == current_win)
  end

  if not skip_guicursor and nvim_win_is_valid(current_win) then
    local bufnr = nvim_win_get_buf(current_win)
    local guicursor = ignore_file_types[bo[bufnr].filetype] and guicursor_hidden or guicursor_default
    return set_guicursor(guicursor)
  end

  return false
end

local update_scheduled = false
local function schedule_window_cursor_update()
  if update_scheduled then
    return
  end

  update_scheduled = true
  schedule(function()
    update_scheduled = false
    if update_window_cursors() then
      redraw()
    end
  end)
end

nvim_create_autocmd("ColorScheme", {
  group = augroup,
  callback = set_highlights,
})

nvim_create_autocmd({ "WinEnter", "WinNew", "BufEnter", "BufWinEnter", "TabEnter" }, {
  group = augroup,
  callback = function()
    update_window_cursors()
  end,
})

nvim_create_autocmd("User", {
  group = augroup,
  pattern = "CursorLineSync",
  callback = function()
    update_window_cursors()
  end,
})

nvim_create_autocmd("FileType", {
  group = augroup,
  callback = function(args)
    local cur = nvim_get_current_win()
    if nvim_win_is_valid(cur) and nvim_win_get_buf(cur) == args.buf then
      update_window_cursors()
    end
  end,
})

nvim_create_autocmd("WinClosed", {
  group = augroup,
  callback = function(ev)
    local win = tonumber(ev.match)
    if win then
      dimmed_wins[win] = nil
      saved_orig_hl[win] = nil
    end
  end,
})

update_window_cursors()

nvim_create_autocmd("CmdlineEnter", {
  group = augroup,
  callback = function()
    cmdline_active = true
    dim_all_windows()
    if ignore_file_types[bo.filetype] then
      redraw()
      schedule(function()
        if cmdline_active then
          set_guicursor(guicursor_default)
          redraw()
        end
      end)
      return
    end
    redraw()
  end,
})

nvim_create_autocmd("CmdlineLeave", {
  group = augroup,
  callback = function()
    cmdline_active = false
    local aborted = vim.v.event and vim.v.event.abort
    if ignore_file_types[bo.filetype] then
      if aborted then
        update_window_cursors()
      else
        update_window_cursors(true)
        schedule_window_cursor_update()
      end
      return
    end

    update_window_cursors()
    if not aborted then
      schedule_window_cursor_update()
    end
  end,
})
