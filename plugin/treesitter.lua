local ts_group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true })

vim.api.nvim_create_autocmd("PackChanged", {
  group = ts_group,
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if name == "nvim-treesitter" and kind == "update" then
      if not ev.data.active then
        vim.cmd.packadd("nvim-treesitter")
      end
      vim.cmd("TSUpdate")
    end
  end,
})

local languages = {
  "bash",
  "blade",
  "c",
  "cpp",
  "css",
  "gdscript",
  "gdshader",
  "godot_resource",
  "html",
  "htmldjango",
  "hyprlang",
  "javascript",
  "json",
  "lua",
  "luadoc",
  "markdown",
  "markdown_inline",
  "nu",
  "odin",
  "python",
  "query",
  "rust",
  "svelte",
  "tsx",
  "typescript",
  "vim",
  "vimdoc",
  "zig",
}

local disable_indent = {
  cpp = true,
  gdscript = true,
  odin = true,
  python = true,
  rust = true,
  zig = true,
}

local ts_loaded = false
local enabled_ft = nil
local ts_indentexpr = nil

local function ensure_treesitter()
  if ts_loaded then
    return
  end
  ts_loaded = true

  vim.pack.add({
    "https://github.com/nvim-treesitter/nvim-treesitter",
    "https://github.com/folke/ts-comments.nvim",
  })

  enabled_ft = {}
  for _, parser in ipairs(languages) do
    for _, ft in ipairs(vim.treesitter.language.get_filetypes(parser)) do
      enabled_ft[ft] = true
    end
  end

  ts_indentexpr = require("nvim-treesitter").indentexpr
  require("ts-comments").setup()

  vim.schedule(function()
    local already_installed = require("nvim-treesitter").get_installed()

    local parsers_to_install = {}
    for i = 1, #languages do
      local parser = languages[i]
      if not vim.tbl_contains(already_installed, parser) then
        parsers_to_install[#parsers_to_install + 1] = parser
      end
    end

    if #parsers_to_install > 0 then
      require("nvim-treesitter").install(parsers_to_install)
    end
  end)
end

vim.api.nvim_create_autocmd("FileType", {
  group = ts_group,
  callback = function(ev)
    local ft = vim.bo[ev.buf].filetype
    if ft == "" then
      return
    end
    ensure_treesitter()
    if enabled_ft[ft] then
      pcall(vim.treesitter.start, ev.buf)
      if not disable_indent[ft] then
        vim.bo[ev.buf].indentexpr = ts_indentexpr
      end
    end
  end,
})

vim.api.nvim_create_autocmd("InsertEnter", {
  group = ts_group,
  once = true,
  callback = function()
    ensure_treesitter()
    vim.pack.add({
      "https://github.com/RRethy/nvim-treesitter-endwise",
      "https://github.com/windwp/nvim-ts-autotag",
    })
    require("nvim-ts-autotag").setup()
    require("nvim-treesitter.endwise")
  end,
})
