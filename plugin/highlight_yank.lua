vim.api.nvim_create_autocmd("TextYankPost", {
  group = vim.api.nvim_create_augroup("highlight-yank", { clear = true }),
  callback = function()
    vim.hl.hl_op({ higroup = "VisualYank", timeout = 200, priority = 999 })
  end,
})
