vim.api.nvim_create_autocmd("InsertEnter", {
  group = vim.api.nvim_create_augroup("UserAutopairs", { clear = true }),
  once = true,
  callback = function()
    vim.pack.add({ "https://github.com/windwp/nvim-autopairs" })
    require("nvim-autopairs").setup({
      enable_check_bracket_line = true,
      enable_afterquote = false,
      ignored_next_char = [=[[%w%%%'%[%"%.%`%$%(%{]]=],
      map_cr = true,
      map_bs = false,
      map_c_h = false,
      map_c_w = false,
    })
  end,
})
