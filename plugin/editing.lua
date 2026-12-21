vim.api.nvim_create_autocmd("VimEnter", {
  group = vim.api.nvim_create_augroup("UserEditing", { clear = true }),
  once = true,
  callback = function()
    vim.schedule(function()
      vim.cmd.packadd("vim-repeat")
      vim.cmd.packadd("vim-surround")
      vim.keymap.set("v", "s", "<Plug>VSurround", { silent = true })
    end)
  end,
})
