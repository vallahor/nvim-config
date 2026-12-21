vim.cmd.packadd("targino.nvim")
-- vim.opt.runtimepath:prepend("C:/projects/targino.nvim")
vim.cmd.colorscheme("targino")

local theme_group = vim.api.nvim_create_augroup("UserTheme", { clear = true })

local function set_gdscript_highlights()
  vim.api.nvim_set_hl(0, "@attribute.gdscript", { fg = "#96674E" })
  vim.api.nvim_set_hl(0, "@string.special.url.gdscript", { fg = "#9B668F" })
end

set_gdscript_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = theme_group,
  callback = set_gdscript_highlights,
})
