local delite_mod = nil

local function get_delite()
  if delite_mod then
    return delite_mod
  end

  vim.cmd.packadd("delite.nvim")
  -- vim.opt.rtp:prepend(vim.fn.expand("~/projects/delite.nvim"))
  local delite = require("delite")
  delite.setup({})

  -- delite.insert_pattern({ pattern = "__[%u%l]+__" })
  delite.insert_default_pairs_priority({ left = "%{", right = "}" }, { not_filetypes = { "lua" } })
  delite.edit_default_pairs("'", { not_filetypes = { "ocaml", "rust" } })
  -- delite.remove_pattern_from_default_pairs("<")

  delite_mod = delite
  return delite
end

local is_macos = vim.uv.os_uname().sysname == "Darwin"
local previous_word_keys = is_macos and { "<M-BS>", "<C-BS>" } or { "<C-BS>" }
local next_word_key = is_macos and "<M-Del>" or "<C-Del>"

-- Native multicursor: Lua/API edits in Insert mode do not cascade to the
-- other cursors, so apply them at each cursor here.
local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")
local function mc_active()
  return #vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, { limit = 1 }) > 0
end

local primary_ns = vim.api.nvim_create_namespace("user.delite.primary")

-- Run a delite action at every cursor, from the last cursor to the first, so
-- an edit never shifts a cursor that is still waiting for its turn.
local function on_each_cursor(delite, action)
  local primary = vim.api.nvim_win_get_cursor(0)
  local primary_id = vim.api.nvim_buf_set_extmark(0, primary_ns, primary[1] - 1, primary[2], {})

  local targets = { { ns = primary_ns, id = primary_id, row = primary[1] - 1, col = primary[2] } }
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, {})) do
    if m[2] ~= primary[1] - 1 or m[3] ~= primary[2] then
      targets[#targets + 1] = { ns = mc_ns, id = m[1], row = m[2], col = m[3] }
    end
  end
  table.sort(targets, function(a, b)
    return a.row > b.row or (a.row == b.row and a.col > b.col)
  end)

  -- Break undo once for the whole multicursor edit instead of once per cursor.
  local prev_disable_undo = delite.config.disable_undo
  if not prev_disable_undo and vim.fn.mode() == "i" then
    vim.o.undolevels = vim.o.undolevels
  end
  delite.config.disable_undo = true

  local ok, err = pcall(function()
    for _, t in ipairs(targets) do
      local pos = vim.api.nvim_buf_get_extmark_by_id(0, t.ns, t.id, {})
      if #pos > 0 then
        vim.api.nvim_win_set_cursor(0, { pos[1] + 1, pos[2] })
        action()
      end
    end
  end)

  delite.config.disable_undo = prev_disable_undo

  local pos = vim.api.nvim_buf_get_extmark_by_id(0, primary_ns, primary_id, {})
  if #pos > 0 then
    vim.api.nvim_win_set_cursor(0, { pos[1] + 1, pos[2] })
  end
  vim.api.nvim_buf_del_extmark(0, primary_ns, primary_id)

  if not ok then
    error(err)
  end
end

local function mc_map(mode, lhs, action_name)
  vim.keymap.set(mode, lhs, function()
    local delite = get_delite()
    local action = delite[action_name]
    if mc_active() and not vim.v.cascading then
      on_each_cursor(delite, action)
    else
      action()
    end
  end)
end

vim.api.nvim_create_autocmd("InsertEnter", {
  group = vim.api.nvim_create_augroup("UserDelite", { clear = true }),
  once = true,
  callback = get_delite,
})

mc_map("i", next_word_key, "next_word")
for _, key in ipairs(previous_word_keys) do
  mc_map("i", key, "previous_word")
  mc_map("n", key, "previous_word_normal_mode")
end

-- delite.previous() ends in feedkeys("<bs>") for most chars, so with cursors
-- use the native <bs>, which cascades.
vim.keymap.set("i", "<bs>", function()
  if mc_active() then
    return "<bs>"
  end
  return "<cmd>lua require('delite').previous()<cr>"
end, { expr = true })
-- vim.keymap.set("i", "<del>", function() get_delite().next() end)

mc_map("n", next_word_key, "next_word_normal_mode")

vim.keymap.set("n", "<bs>", function()
  get_delite().previous_normal_mode()
end)
vim.keymap.set("n", "<del>", function()
  get_delite().next_normal_mode()
end)

mc_map("n", "J", "join")
mc_map("i", "<c-j>", "join")
