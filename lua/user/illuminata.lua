local b = vim.b
local bo = vim.bo
local getpos = vim.fn.getpos
local getregion = vim.fn.getregion
local line = vim.fn.line
local matchadd = vim.fn.matchadd
local matchaddpos = vim.fn.matchaddpos
local matchdelete = vim.fn.matchdelete
local matchstrpos = vim.fn.matchstrpos
local nvim_buf_get_changedtick = vim.api.nvim_buf_get_changedtick
local nvim_buf_get_lines = vim.api.nvim_buf_get_lines
local nvim_create_augroup = vim.api.nvim_create_augroup
local nvim_create_autocmd = vim.api.nvim_create_autocmd
local nvim_get_current_buf = vim.api.nvim_get_current_buf
local nvim_get_current_line = vim.api.nvim_get_current_line
local nvim_get_current_win = vim.api.nvim_get_current_win
local nvim_get_mode = vim.api.nvim_get_mode
local nvim_set_hl = vim.api.nvim_set_hl
local nvim_win_get_buf = vim.api.nvim_win_get_buf
local nvim_win_get_cursor = vim.api.nvim_win_get_cursor
local nvim_win_is_valid = vim.api.nvim_win_is_valid

local string_find = string.find
local string_gsub = string.gsub
local string_sub = string.sub
local table_concat = table.concat

local max = math.max
local min = math.min

local HL_GROUP = "Cursorword"
local MAX_LINE_LEN = 10000
local MAX_WORD_LEN = 256
local MAX_SINGLE_VISUAL_LEN = 500
local MAX_VISUAL_LINES = 200
local MAX_MATCH_POS = 500

local disabled_filetypes = {
  NvimTree = true,
  ["neo-tree"] = true,
  SidebarNvim = true,
}

local function set_hl()
  nvim_set_hl(0, HL_GROUP, {
    sp = "none",
    fg = "none",
    bg = "#2D2829",
  })
end

set_hl()

local disabled_bufs = {}
local last_pattern = {}
local last_word_ctx = {}
local matches = {}

local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")
local function mc_active()
  local mc = package.loaded["user.multi_cursors"]
  if type(mc) == "table" and mc.is_active then
    return mc.is_active()
  end
  return #vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, { limit = 1 }) > 0
end

local function escape_very_nomagic(text)
  return (string_gsub(text, "\\", "\\\\"))
end

local function is_buf_disabled(buf)
  local flag = b[buf].cursorword_disable
  if flag ~= nil then
    return flag == true
  end
  if disabled_filetypes[bo[buf].filetype] then
    b[buf].cursorword_disable = true
    return true
  end
  return false
end

local function clear(win)
  win = win or nvim_get_current_win()

  last_pattern[win] = nil
  last_word_ctx[win] = nil

  local id = matches[win]
  if not id then
    return
  end

  matches[win] = nil
  if nvim_win_is_valid(win) then
    pcall(matchdelete, id, win)
  end
end

local function set_match(win, pattern, priority)
  if last_pattern[win] == pattern then
    return true
  end

  clear(win)
  local ok, id = pcall(matchadd, HL_GROUP, pattern, priority, -1, { window = win })
  if ok and id and id ~= -1 then
    matches[win] = id
    last_pattern[win] = pattern
    return true
  end
  return false
end

local function set_match_visual(win, mode, selected_lines)
  local n = #selected_lines
  if n > MAX_VISUAL_LINES then
    clear(win)
    return
  end

  local lens = {}
  local has_non_ws = false
  local total_chars = 0
  for i = 1, n do
    local s = selected_lines[i]
    local len = #s
    lens[i] = len
    total_chars = total_chars + len
    if not has_non_ws and string_find(s, "%S") then
      has_non_ws = true
    end
  end

  if not has_non_ws or total_chars > MAX_LINE_LEN then
    clear(win)
    return
  end

  local buf = nvim_win_get_buf(win)
  local tick = nvim_buf_get_changedtick(buf)
  local top = max(line("w0", win) - n, 1)
  local bot = min(line("w$", win) + n, line("$", win))
  local pattern = mode
    .. "\0"
    .. buf
    .. "\0"
    .. tick
    .. "\0"
    .. top
    .. ":"
    .. bot
    .. "\0"
    .. table_concat(selected_lines, "\n")

  if last_pattern[win] == pattern then
    return
  end

  clear(win)
  last_pattern[win] = pattern

  local buf_lines = nvim_buf_get_lines(buf, top - 1, bot, false)
  local total = #buf_lines
  local limit = total - n + 1
  local offset = top - 1
  local pos = {}

  if mode == "V" then
    local first = selected_lines[1]
    local row = 1
    while row <= limit and #pos < MAX_MATCH_POS do
      if buf_lines[row] == first then
        local matched = true
        for i = 2, n do
          if buf_lines[row + i - 1] ~= selected_lines[i] then
            matched = false
            break
          end
        end
        if matched then
          local base = offset + row
          for i = 1, n do
            local line_len = lens[i]
            if line_len >= 1 then
              pos[#pos + 1] = { base + i - 1, 1, line_len }
            end
          end
          row = row + n
        else
          row = row + 1
        end
      else
        row = row + 1
      end
    end
  elseif mode == "\22" then
    local anchor = 1
    for i = 1, n do
      if lens[i] > 0 then
        anchor = i
        break
      end
    end
    local anchor_str = selected_lines[anchor]
    local anchor_len = lens[anchor]

    for row = 1, limit do
      if #pos >= MAX_MATCH_POS then
        break
      end
      local anchor_line = buf_lines[row + anchor - 1]
      local init = 1
      while true do
        local col = string_find(anchor_line, anchor_str, init, true)
        if not col then
          break
        end
        local matched = true
        for i = 1, n do
          if i ~= anchor then
            local bline = buf_lines[row + i - 1]
            local slen = lens[i]
            if slen == 0 then
              if #bline >= col then
                matched = false
                break
              end
            elseif #bline < col + slen - 1 or string_sub(bline, col, col + slen - 1) ~= selected_lines[i] then
              matched = false
              break
            end
          end
        end
        if matched then
          local base = offset + row
          for i = 1, n do
            local line_len = lens[i]
            if line_len >= 1 then
              pos[#pos + 1] = { base + i - 1, col, line_len }
            end
          end
          if #pos >= MAX_MATCH_POS then
            break
          end
          init = col + anchor_len
        else
          init = col + 1
        end
      end
    end
  else
    local first = selected_lines[1]
    local last = selected_lines[n]
    local first_len = lens[1]
    local last_len = lens[n]
    local row = 1

    while row <= limit and #pos < MAX_MATCH_POS do
      local buf_line = buf_lines[row]
      local first_ok = first_len == 0
        or (#buf_line >= first_len and string_sub(buf_line, #buf_line - first_len + 1) == first)

      if first_ok then
        local matched = true
        for i = 2, n - 1 do
          if buf_lines[row + i - 1] ~= selected_lines[i] then
            matched = false
            break
          end
        end
        local last_line = buf_lines[row + n - 1]
        if matched and last_len > 0 then
          if #last_line < last_len or string_sub(last_line, 1, last_len) ~= last then
            matched = false
          end
        end
        if matched then
          local base = offset + row
          local col = #buf_line - first_len + 1
          for i = 1, n do
            local line_len = lens[i]
            if line_len >= 1 then
              pos[#pos + 1] = { base + i - 1, i == 1 and col or 1, line_len }
            end
          end
          if first_len > 0 and last_len > 0 and #last_line < first_len + last_len then
            row = row + n
          else
            row = row + n - 1
          end
        else
          row = row + 1
        end
      else
        row = row + 1
      end
    end
  end

  if #pos > 0 then
    local ok, id = pcall(matchaddpos, HL_GROUP, pos, 200, -1, { window = win })
    if ok and id and id ~= -1 then
      matches[win] = id
    end
  end
end

local function highlight(mode)
  local win = nvim_get_current_win()
  local buf = nvim_get_current_buf()

  local disabled = disabled_bufs[buf]
  if disabled == nil then
    disabled = is_buf_disabled(buf)
    disabled_bufs[buf] = disabled
  end
  if disabled then
    clear(win)
    return
  end

  -- Multicursor replays actions at each cursor; only follow the primary one.
  if vim.v.cascading then
    return
  end

  if mode == "v" or mode == "V" or mode == "\22" then
    local from = getpos("v")
    local to = getpos(".")
    local lines = getregion(from, to, { type = mode })

    if #lines == 1 then
      local text = lines[1]
      ---@cast text string

      if #text >= 2 and #text <= MAX_SINGLE_VISUAL_LEN and string_find(text, "%S") then
        local escaped = escape_very_nomagic(text)
        if mode == "V" then
          set_match(win, [[\C\V\^]] .. escaped .. [[\$]], 10)
        else
          set_match(win, [[\C\V]] .. escaped, 10)
        end
      else
        clear(win)
      end
    elseif #lines > 1 then
      set_match_visual(win, mode, lines)
    else
      clear(win)
    end
    return
  elseif mode ~= "n" and mode ~= "no" then
    clear(win)
    return
  end

  local cursor = nvim_win_get_cursor(win)
  local row, col = cursor[1], cursor[2]
  local tick = nvim_buf_get_changedtick(buf)
  local ctx = last_word_ctx[win]
  if ctx and ctx.buf == buf and ctx.tick == tick and ctx.row == row and col >= ctx.col_start and col < ctx.col_end then
    return
  end

  local cur_line = nvim_get_current_line()
  if #cur_line == 0 or #cur_line > MAX_LINE_LEN or col >= #cur_line then
    clear(win)
    return
  end

  local m = matchstrpos(cur_line, [[\k*\%]] .. (col + 1) .. [[c\k\+]])
  local word = m[1]
  ---@cast word string
  if #word > 0 and #word <= MAX_WORD_LEN then
    if set_match(win, [[\C\V\<]] .. escape_very_nomagic(word) .. [[\>]], 100) then
      last_word_ctx[win] = {
        buf = buf,
        tick = tick,
        row = row,
        col_start = m[2],
        col_end = m[3],
      }
    end
  else
    clear(win)
  end
end

local augroup = nvim_create_augroup("cursorword", { clear = true })

nvim_create_autocmd("ColorScheme", {
  group = augroup,
  callback = set_hl,
})

nvim_create_autocmd({ "CursorMoved", "TextChanged" }, {
  group = augroup,
  callback = function()
    highlight(nvim_get_mode().mode)
  end,
})

-- After a multicursor action, sync with the primary cursor (cached when unchanged).
nvim_create_autocmd("SafeState", {
  group = augroup,
  callback = function()
    if mc_active() then
      highlight(nvim_get_mode().mode)
    end
  end,
})

nvim_create_autocmd("WinScrolled", {
  group = augroup,
  callback = function()
    local mode = nvim_get_mode().mode
    if mode == "v" or mode == "V" or mode == "\22" then
      highlight(mode)
    end
  end,
})

nvim_create_autocmd("ModeChanged", {
  group = augroup,
  callback = function()
    highlight(nvim_get_mode().mode)
  end,
})

nvim_create_autocmd({ "InsertEnter", "TermEnter", "BufLeave", "WinLeave" }, {
  group = augroup,
  callback = function()
    clear()
  end,
})

nvim_create_autocmd("WinClosed", {
  group = augroup,
  callback = function(ev)
    local win = tonumber(ev.match)
    if win then
      last_pattern[win] = nil
      last_word_ctx[win] = nil
      matches[win] = nil
    end
  end,
})

nvim_create_autocmd("BufWipeout", {
  group = augroup,
  callback = function(ev)
    disabled_bufs[ev.buf] = nil
  end,
})

nvim_create_autocmd("FileType", {
  group = augroup,
  callback = function(ev)
    local disabled = is_buf_disabled(ev.buf)
    disabled_bufs[ev.buf] = disabled
    if disabled and ev.buf == nvim_get_current_buf() then
      clear()
    end
  end,
})

nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
  group = augroup,
  callback = function(ev)
    disabled_bufs[ev.buf] = is_buf_disabled(ev.buf)
    highlight(nvim_get_mode().mode)
  end,
})
