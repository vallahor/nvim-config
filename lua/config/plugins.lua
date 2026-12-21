local pack_group = vim.api.nvim_create_augroup("UserPack", { clear = true })

vim.api.nvim_create_autocmd("PackChanged", {
  group = pack_group,
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if kind ~= "install" and kind ~= "update" then
      return
    end

    if name == "blink.cmp" then
      vim.system({ "cargo", "build", "--release" }, { cwd = ev.data.path }):wait()
    elseif name == "fff" then
      if not ev.data.active then
        vim.cmd.packadd("fff")
      end
      require("fff.download").download_or_build_binary()
    elseif name == "nvim-treesitter" then
      if not ev.data.active then
        vim.cmd.packadd("nvim-treesitter")
      end
      if kind == "update" then
        vim.cmd("TSUpdate")
      elseif kind == "install" and vim.fn.exists(":TSInstallMissing") == 2 then
        vim.cmd("TSInstallMissing")
      end
    end
  end,
})

vim.pack.add({
  { src = "https://github.com/Saghen/blink.cmp", version = vim.version.range("*") },
  "https://github.com/stevearc/conform.nvim",
  "https://github.com/vallahor/delite.nvim",
  "https://github.com/dmtrKovalenko/fff",
  "https://github.com/vallahor/galfo",
  "https://github.com/zapling/mason-conform.nvim",
  "https://github.com/mason-org/mason-lspconfig.nvim",
  "https://github.com/mason-org/mason.nvim",
  "https://github.com/echasnovski/mini.icons",
  "https://github.com/echasnovski/mini.pick",
  "https://github.com/windwp/nvim-autopairs",
  "https://github.com/neovim/nvim-lspconfig",
  "https://github.com/chrisgrieser/nvim-spider",
  "https://github.com/nvim-tree/nvim-tree.lua",
  "https://github.com/nvim-treesitter/nvim-treesitter",
  "https://github.com/RRethy/nvim-treesitter-endwise",
  "https://github.com/windwp/nvim-ts-autotag",
  "https://github.com/chrisgrieser/nvim-various-textobjs",
  "https://github.com/Tetralux/odin.vim",
  "https://github.com/vallahor/targino.nvim",
  "https://github.com/folke/ts-comments.nvim",
  "https://github.com/habamax/vim-godot",
  "https://github.com/tpope/vim-repeat",
  "https://github.com/tpope/vim-surround",
  "https://codeberg.org/ziglang/zig.vim",
}, { load = function() end })

local lang_packs = {
  { plugin = "zig.vim", pattern = { "*.zig", "*.zon" } },
  { plugin = "odin.vim", pattern = { "*.odin" } },
  { plugin = "vim-godot", pattern = { "*.gd", "*.gdshader", "*.tscn", "*.tres" } },
}

for _, spec in ipairs(lang_packs) do
  vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile" }, {
    group = pack_group,
    pattern = spec.pattern,
    once = true,
    callback = function()
      vim.cmd.packadd(spec.plugin)
    end,
  })
end
