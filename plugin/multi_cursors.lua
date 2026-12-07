vim.pack.add({ "https://github.com/jake-stewart/multicursor.nvim" })
local mc = require("multicursor-nvim")
mc.setup()

-- Disable and enable cursors.
vim.keymap.set({ "n", "x" }, "<c-q>", mc.toggleCursor)

-- Add a cursor for all matches of cursor word/selection in the document.
vim.keymap.set({ "n", "x" }, "<c-u>", mc.matchAllAddCursors)
-- bring back cursors if you accidentally clear them
vim.keymap.set("n", "Z", mc.restoreCursors)
vim.keymap.set("n", "<c-z>", mc.restoreCursors)

-- Add or skip cursor above/below the main cursor.
vim.keymap.set({ "n", "x" }, "<c-k>", function()
  mc.lineAddCursor(-1)
end)
vim.keymap.set({ "n", "x" }, "<c-j>", function()
  mc.lineAddCursor(1)
end)
vim.keymap.set({ "n", "x" }, "<c-s-k>", function()
  mc.lineSkipCursor(-1)
end)
vim.keymap.set({ "n", "x" }, "<c-s-j>", function()
  mc.lineSkipCursor(1)
end)

-- Add or skip adding a new cursor by matching word/selection
vim.keymap.set({ "n", "x" }, "<c-l>", function()
  mc.matchAddCursor(1)
end)
vim.keymap.set({ "n", "x" }, "<c-s-l>", function()
  mc.matchSkipCursor(1)
end)
vim.keymap.set({ "n", "x" }, "<c-h>", function()
  mc.matchAddCursor(-1)
end)
vim.keymap.set({ "n", "x" }, "<c-s-h>", function()
  mc.matchSkipCursor(-1)
end)
-- Align cursor columns.
vim.keymap.set("n", "<c-s-a>", mc.alignCursors)

-- -- Split visual selections by regex.
-- vim.keymap.set("x", "<c-s-s>", mc.splitCursors)

-- match new cursors within visual selections by regex.
vim.keymap.set("x", "<c-s-m>", mc.matchCursors)

-- Add and remove cursors with control + left click.
vim.keymap.set("n", "<c-leftmouse>", mc.handleMouse)
vim.keymap.set("n", "<c-leftdrag>", mc.handleMouseDrag)
vim.keymap.set("n", "<c-leftrelease>", mc.handleMouseRelease)

-- Append/insert for each line of visual selections.
-- Similar to block selection insertion.
vim.keymap.set("v", "I", mc.insertVisual)
vim.keymap.set("v", "A", mc.appendVisual)

vim.keymap.set({ "n", "x" }, "gA", mc.sequenceIncrement)
vim.keymap.set({ "n", "x" }, "gX", mc.sequenceDecrement)

-- Mappings defined in a keymap layer only apply when there are
-- multiple cursors. This lets you have overlapping mappings.
mc.addKeymapLayer(function(layerSet)
  -- -- Select a different cursor as the main one.
  layerSet({ "n", "x" }, "<c-{>", mc.prevCursor)
  layerSet({ "n", "x" }, "<c-}>", mc.nextCursor)

  -- -- Delete the main cursor.
  -- layerSet({ "n", "x" }, "<leader>x", mc.deleteCursor)

  layerSet("n", "<esc>", function()
    mc.clearCursors()
  end)

  layerSet("n", "<c-m>", function()
    mc.enableCursors()
  end)

  layerSet("i", "<c-v>", "<c-r>+")
  layerSet("n", "<c-p>", '"*p')
  layerSet("n", "<c-P>", '"*P')
  layerSet({ "v", "x" }, "<c-p>", '"*P')
end)

local mc_group = vim.api.nvim_create_augroup("UserMultiCursors", { clear = true })

local function set_highlights()
  local hl = vim.api.nvim_set_hl
  hl(0, "MultiCursorCursor", { link = "Cursor" })
  hl(0, "MultiCursorVisual", { link = "Visual" })
  hl(0, "MultiCursorSign", { link = "SignColumn" })
  hl(0, "MultiCursorMatchPreview", { link = "Search" })
  hl(0, "MultiCursorDisabledCursor", { link = "Cursor" })
  hl(0, "MultiCursorDisabledVisual", { link = "Visual" })
  hl(0, "MultiCursorDisabledSign", { link = "SignColumn" })
end

set_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = mc_group,
  callback = set_highlights,
})

local matchdelete = vim.fn.matchdelete
local mc_ns = vim.api.nvim_get_namespaces()["multicursor-nvim"]
---@type { win: integer, id: integer }[]
local mc_matches = {}

mc.onSafeState(function()
  for i = 1, #mc_matches do
    local entry = mc_matches[i]
    if vim.api.nvim_win_is_valid(entry.win) then
      pcall(matchdelete, entry.id, entry.win)
    end
  end
  mc_matches = {}

  if not mc_ns or not mc.hasCursors() then
    return
  end

  local win = vim.api.nvim_get_current_win()
  local cursor_pos = {}
  local selection_pos = {}

  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, { details = true })) do
    local details = m[4]
    ---@cast details vim.api.keyset.extmark_details

    local hl_group = details.hl_group
    if hl_group == "MultiCursorCursor" then
      cursor_pos[#cursor_pos + 1] = { m[2] + 1, m[3] + 1, details.end_col and (details.end_col - m[3]) or 1 }
    elseif hl_group then
      selection_pos[#selection_pos + 1] = { m[2] + 1, m[3] + 1, details.end_col and (details.end_col - m[3]) or 1 }
    end
  end

  if #cursor_pos > 0 then
    local ok, id = pcall(vim.fn.matchaddpos, "MultiCursorCursor", cursor_pos, 1000, -1, { window = win })
    if ok and id and id ~= -1 then
      mc_matches[#mc_matches + 1] = { win = win, id = id }
    end
  end
  if #selection_pos > 0 then
    local ok, id = pcall(vim.fn.matchaddpos, "MultiCursorVisual", selection_pos, 999, -1, { window = win })
    if ok and id and id ~= -1 then
      mc_matches[#mc_matches + 1] = { win = win, id = id }
    end
  end
end)
