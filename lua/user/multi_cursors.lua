-- Native multicursor (:h multicursor), with the same binds and highlights as
-- the old multicursor.nvim config.
local api = vim.api
local fn = vim.fn
local keymap = vim.keymap.set
local mc_ns = api.nvim_create_namespace("nvim.multicursor")

local function active()
  return #api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, { limit = 1 }) > 0
end

-- HIGHLIGHTS --
local mc_group = api.nvim_create_augroup("UserMultiCursors", { clear = true })
local mc_insert_group = api.nvim_create_augroup("UserMultiCursorsInsert", { clear = true })
local mc_insert_attached = false
local mc_is_active = false

local function set_highlights()
  api.nvim_set_hl(0, "MCursor", { link = "Cursor" })
  api.nvim_set_hl(0, "MCursorVisual", { link = "Visual" })
end

set_highlights()
api.nvim_create_autocmd("ColorScheme", { group = mc_group, callback = set_highlights })

-- Ghostty supports the Kitty multiple-cursors protocol, which only draws cursor
-- shapes. Keep the highlight renderer (hl-MCursor), like the old plugin.
local ok_core, mc_core = pcall(require, "vim._core.mcursor")
if ok_core then
  mc_core.tty_cursors(false)
  mc_core.tty_cursors = function() end
end

-- Match overlays: illuminata uses matchadd(), and matches are drawn over
-- extmarks. Repaint cursors/selections as matches, like the old config did.
local mc_cursor_ns = api.nvim_create_namespace("nvim.multicursor.cursor")
local mc_visual_ns = api.nvim_create_namespace("nvim.multicursor.visual")
---@type { win: integer, id: integer }[]
local mc_matches = {}
local last_overlay_key = nil

local function clear_overlays()
  for i = 1, #mc_matches do
    local entry = mc_matches[i]
    if api.nvim_win_is_valid(entry.win) then
      pcall(fn.matchdelete, entry.id, entry.win)
    end
  end
  mc_matches = {}
  last_overlay_key = nil
end

local refresh_overlays

local function set_insert_tracking(enabled)
  if enabled == mc_insert_attached then
    return
  end
  mc_insert_attached = enabled
  if enabled then
    api.nvim_create_autocmd({ "CursorMovedI", "TextChangedI" }, {
      group = mc_insert_group,
      callback = refresh_overlays,
    })
  else
    api.nvim_clear_autocmds({ group = mc_insert_group })
  end
end

refresh_overlays = function()
  if vim.v.cascading then
    return
  end

  if not active() then
    mc_is_active = false
    set_insert_tracking(false)
    if #mc_matches > 0 then
      clear_overlays()
    end
    return
  end

  mc_is_active = true
  set_insert_tracking(true)
  local win = api.nvim_get_current_win()
  local buf = api.nvim_win_get_buf(win)
  local cursor_marks = api.nvim_buf_get_extmarks(buf, mc_cursor_ns, 0, -1, {})
  if #cursor_marks == 0 then
    cursor_marks = api.nvim_buf_get_extmarks(buf, mc_ns, 0, -1, {})
  end

  local cursor_pos = {}
  for _, m in ipairs(cursor_marks) do
    cursor_pos[#cursor_pos + 1] = { m[2] + 1, m[3] + 1, 1 }
  end

  local selection_pos = {}
  for _, m in ipairs(api.nvim_buf_get_extmarks(buf, mc_visual_ns, 0, -1, { details = true })) do
    local row, col, details = m[2], m[3], m[4]
    local end_row = details.end_row or row
    local end_col = details.end_col or (col + 1)
    if row == end_row then
      selection_pos[#selection_pos + 1] = { row + 1, col + 1, math.max(end_col - col, 1) }
    else
      local line = api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
      selection_pos[#selection_pos + 1] = { row + 1, col + 1, math.max(#line - col, 1) }
      for r = row + 1, end_row - 1 do
        selection_pos[#selection_pos + 1] = { r + 1 }
      end
      if end_col > 0 then
        selection_pos[#selection_pos + 1] = { end_row + 1, 1, end_col }
      end
    end
  end

  local key_parts = { win }
  for i = 1, #cursor_pos do
    local p = cursor_pos[i]
    key_parts[#key_parts + 1] = p[1] .. ":" .. p[2]
  end
  key_parts[#key_parts + 1] = "|"
  for i = 1, #selection_pos do
    local p = selection_pos[i]
    key_parts[#key_parts + 1] = p[1] .. ":" .. (p[2] or 0) .. ":" .. (p[3] or 0)
  end
  local overlay_key = table.concat(key_parts, ",")
  if overlay_key == last_overlay_key then
    return
  end

  clear_overlays()
  last_overlay_key = overlay_key

  -- matchaddpos() takes at most 8 positions per call.
  local function add(group, positions, priority)
    for i = 1, #positions, 8 do
      local chunk = { unpack(positions, i, math.min(i + 7, #positions)) }
      local ok, id = pcall(fn.matchaddpos, group, chunk, priority, -1, { window = win })
      if ok and id and id ~= -1 then
        mc_matches[#mc_matches + 1] = { win = win, id = id }
      end
    end
  end
  add("MCursor", cursor_pos, 1000)
  add("MCursorVisual", selection_pos, 999)
end

api.nvim_create_autocmd("SafeState", {
  group = mc_group,
  callback = refresh_overlays,
})

-- HELPERS --
-- Lines to the next non-empty line in `dir` (the plugin skips empty lines).
local function line_step(dir)
  local row = api.nvim_win_get_cursor(0)[1]
  local last = api.nvim_buf_line_count(0)
  local n = 0
  repeat
    row = row + dir
    n = n + 1
  until row < 1 or row > last or fn.getline(row) ~= ""
  if row < 1 or row > last then
    return nil
  end
  return n
end

local function selection_pattern()
  local region = fn.getregion(fn.getpos("v"), fn.getpos("."), { type = fn.mode() })
  local text = table.concat(region, "\n")
  if text == "" then
    return nil
  end
  return "\\V" .. (fn.escape(text, "\\/"):gsub("\n", "\\n"))
end

-- Add a cursor at every match of `pattern`, at the same offset as the primary
-- inside its match. The match under the primary gets no extra cursor.
local function add_all(pattern)
  local cur = api.nvim_win_get_cursor(0)
  local function under_primary(m)
    return m.lnum == cur[1] and m.byteidx <= cur[2] and cur[2] < m.byteidx + math.max(#m.text, 1)
  end
  local offset = 0
  local matches = fn.matchbufline("%", pattern, 1, "$")
  for _, m in ipairs(matches) do
    if under_primary(m) then
      offset = cur[2] - m.byteidx
    end
  end
  for _, m in ipairs(matches) do
    if not under_primary(m) then
      api.nvim_buf_set_extmark(0, mc_ns, m.lnum - 1, m.byteidx + offset, {})
    end
  end
  vim.bo.follow = true
end

-- Primary cursor and all cursors, sorted by position.
local function all_positions()
  local cur = api.nvim_win_get_cursor(0)
  local pts = { { row = cur[1] - 1, col = cur[2] } }
  for _, m in ipairs(api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, {})) do
    if m[2] ~= pts[1].row or m[3] ~= pts[1].col then
      pts[#pts + 1] = { row = m[2], col = m[3] }
    end
  end
  table.sort(pts, function(a, b)
    return a.row < b.row or (a.row == b.row and a.col < b.col)
  end)
  return pts
end

-- BINDS --
-- Add or remove a cursor under the main cursor; cursors stop following.
keymap("n", "<c-q>", "Q")

-- Add a cursor for all matches of cursor word/selection in the document.
keymap("n", "<c-u>", function()
  if vim.v.cascading then
    return
  end
  local word = fn.expand("<cword>")
  if word ~= "" then
    add_all("\\V\\<" .. fn.escape(word, "\\") .. "\\>")
  end
end)
keymap("n", "<Plug>(user-mc-add-search)", function()
  add_all(fn.getreg("/"))
end)
keymap("x", "<c-u>", function()
  local pattern = selection_pattern()
  if not pattern then
    return "<esc>"
  end
  fn.setreg("/", pattern)
  return "<esc>`<<Plug>(user-mc-add-search)gn"
end, { expr = true, remap = true })

-- bring back cursors if you accidentally clear them
keymap("n", "Z", "gQ1q=")
keymap("n", "<c-z>", "gQ1q=")

-- Add or skip cursor above/below the main cursor.
local function line_cursor(dir, add)
  return function()
    local n = line_step(dir)
    if vim.v.cascading or not n then
      return ""
    end
    return (add and "1Q" or "2q=") .. n .. (dir > 0 and "j" or "k") .. "1q="
  end
end
keymap("n", "<c-k>", line_cursor(-1, true), { expr = true })
keymap("n", "<c-j>", line_cursor(1, true), { expr = true })
keymap("n", "<c-s-k>", line_cursor(-1, false), { expr = true })
keymap("n", "<c-s-j>", line_cursor(1, false), { expr = true })

-- Add or skip adding a new cursor by matching word/selection
local function match_cursor(dir, add)
  return function()
    if vim.v.cascading then
      return ""
    end
    local prefix = add and "1Q" or "2q="
    if fn.mode() == "n" then
      return prefix .. (dir > 0 and "*" or "#") .. "1q="
    end
    local pattern = selection_pattern()
    if not pattern then
      return "<esc>"
    end
    fn.setreg("/", pattern)
    return "<esc>`<" .. prefix .. (dir > 0 and "n" or "N") .. "1q=gn"
  end
end
keymap({ "n", "x" }, "<c-l>", match_cursor(1, true), { expr = true })
keymap({ "n", "x" }, "<c-s-l>", match_cursor(1, false), { expr = true })
keymap({ "n", "x" }, "<c-h>", match_cursor(-1, true), { expr = true })
keymap({ "n", "x" }, "<c-s-h>", match_cursor(-1, false), { expr = true })

-- Align cursor columns.
keymap("n", "<c-s-a>", function()
  if vim.v.cascading or not active() then
    return
  end
  local pts = all_positions()
  local max = 0
  for _, p in ipairs(pts) do
    local line = api.nvim_buf_get_lines(0, p.row, p.row + 1, true)[1]
    p.width = fn.strdisplaywidth(line:sub(1, p.col))
    max = math.max(max, p.width)
  end
  local cur = api.nvim_win_get_cursor(0)
  local new_col = cur[2]
  for i = #pts, 1, -1 do
    local p = pts[i]
    local pad = max - p.width
    if pad > 0 then
      api.nvim_buf_set_text(0, p.row, p.col, p.row, p.col, { string.rep(" ", pad) })
      if p.row == cur[1] - 1 and p.col == cur[2] then
        new_col = cur[2] + pad
      end
    end
  end
  api.nvim_win_set_cursor(0, { cur[1], new_col })
end)

-- match new cursors within visual selections by regex.
keymap("x", "<c-s-m>", "zq/")

-- Add and remove cursors with control + left click: <C-LeftMouse> is built in.

-- Append/insert for each line of visual selections.
-- Similar to block selection insertion.
keymap("x", "I", "QI")
keymap("x", "A", "QA")

-- Increment/decrement numbers as one sequence over all cursors (1, 2, 3, ...).
local function sequence(dir)
  return function()
    if vim.v.cascading then
      return
    end
    local count = vim.v.count1
    if not active() then
      api.nvim_feedkeys(count .. "g" .. vim.keycode(dir > 0 and "<c-a>" or "<c-x>"), "n", false)
      return
    end
    local pts = all_positions()
    for i = #pts, 1, -1 do
      local p = pts[i]
      local line = api.nvim_buf_get_lines(0, p.row, p.row + 1, true)[1]
      for s, num, e in line:gmatch("()(%-?%d+)()") do
        if e - 1 > p.col then
          local value = tostring(tonumber(num) + dir * count * i)
          api.nvim_buf_set_text(0, p.row, s - 1, p.row, e - 1, { value })
          break
        end
      end
    end
  end
end
keymap({ "n", "x" }, "gA", sequence(1))
keymap({ "n", "x" }, "gX", sequence(-1))

-- These binds only apply when there are multiple cursors.
-- Select a different cursor as the main one (rotate).
local function rotate(dir)
  return function()
    if vim.v.cascading or not active() then
      return
    end
    local cur = api.nvim_win_get_cursor(0)
    local row, col = cur[1] - 1, cur[2]
    local marks = api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, {})
    local target
    if dir > 0 then
      for _, m in ipairs(marks) do
        if m[2] > row or (m[2] == row and m[3] > col) then
          target = m
          break
        end
      end
      target = target or marks[1]
    else
      for i = #marks, 1, -1 do
        local m = marks[i]
        if m[2] < row or (m[2] == row and m[3] < col) then
          target = m
          break
        end
      end
      target = target or marks[#marks]
    end
    api.nvim_buf_del_extmark(0, mc_ns, target[1])
    api.nvim_buf_set_extmark(0, mc_ns, row, col, {})
    api.nvim_win_set_cursor(0, { target[2] + 1, target[3] })
  end
end
keymap({ "n", "x" }, "<c-{>", rotate(-1))
keymap({ "n", "x" }, "<c-}>", rotate(1))

local previous_esc = fn.maparg("<esc>", "n", false, true)
keymap("n", "<esc>", function()
  if active() then
    api.nvim_buf_clear_namespace(0, mc_ns, 0, -1)
    mc_is_active = false
    set_insert_tracking(false)
    clear_overlays()
  elseif type(previous_esc.callback) == "function" then
    previous_esc.callback()
  else
    api.nvim_feedkeys(vim.keycode("<esc>"), "n", false)
  end
end)

local function layer(rhs, lhs)
  return function()
    return active() and rhs or lhs
  end
end
keymap("n", "<c-m>", layer("1q=", ""), { expr = true })
keymap("n", "<c-p>", layer('"*p', "<c-p>"), { expr = true })
keymap("n", "<c-P>", layer('"*P', "<c-P>"), { expr = true })
keymap("x", "<c-p>", layer('"*P', "<c-p>"), { expr = true })
return {
  is_active = function()
    return mc_is_active
  end,
}
