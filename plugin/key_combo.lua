local kc = require("user.key_combo")

kc.clear()
kc.setup({ timeout = 100 })

-- Esc chord key used by :KeyCombo profiles (e.g. "jk", ",.", "sdf")
local esc_chord = "jk"
local esc_modes = { "i", "c", "x", "s", "t" }

-- Custom combos (stay active regardless of :KeyCombo profile):
-- kc.map("i", ",.", "<Esc>")
-- kc.map("i", "df", "=>")
-- kc.map("i", "sdf", "<Esc>")
-- kc.map("n", "<Space>w", "<Cmd>write<CR>")

local function apply_profile(profile)
  if profile ~= "insert" and profile ~= "all" and profile ~= "off" then
    vim.notify("KeyCombo: unknown profile '" .. tostring(profile) .. "' (use insert, all, off)", vim.log.levels.ERROR)
    return false
  end

  kc.unmap(esc_modes, esc_chord)

  if profile == "insert" then
    kc.map("i", esc_chord, "<Esc>")
  elseif profile == "all" then
    kc.map({ "i", "x", "s" }, esc_chord, "<Esc>")
    kc.map("c", esc_chord, "<C-c>")
    kc.map("t", esc_chord, "<C-\\><C-n>")
  end

  return true
end

local active_profile = "insert"
apply_profile(active_profile)

vim.api.nvim_create_user_command("KeyCombo", function(cmd_opts)
  local arg = cmd_opts.args
  local target = arg ~= "" and arg or (active_profile == "all" and "insert" or "all")
  if apply_profile(target) then
    active_profile = target
    vim.notify("KeyCombo: " .. active_profile)
  end
end, {
  nargs = "?",
  complete = function()
    return { "insert", "all", "off" }
  end,
  desc = "Switch or toggle key_combo profile (insert / all / off)",
})
