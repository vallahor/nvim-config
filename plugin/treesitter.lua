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

vim.pack.add({
  "https://github.com/nvim-treesitter/nvim-treesitter",
  "https://github.com/RRethy/nvim-treesitter-endwise",
  "https://github.com/windwp/nvim-ts-autotag",
  "https://github.com/folke/ts-comments.nvim",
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

local disable_indent = {
  cpp = true,
  gdscript = true,
  odin = true,
  python = true,
  rust = true,
  zig = true,
}

local patterns = {}
local seen_patterns = {}
for _, parser in ipairs(languages) do
  local parser_patterns = vim.treesitter.language.get_filetypes(parser)
  for _, pp in pairs(parser_patterns) do
    if not seen_patterns[pp] then
      seen_patterns[pp] = true
      patterns[#patterns + 1] = pp
    end
  end
end

local ts_indentexpr = require("nvim-treesitter").indentexpr

vim.api.nvim_create_autocmd("FileType", {
  group = ts_group,
  pattern = patterns,
  callback = function(ev)
    pcall(vim.treesitter.start, ev.buf)
    local lang = vim.bo[ev.buf].filetype
    if not disable_indent[lang] then
      vim.bo[ev.buf].indentexpr = ts_indentexpr
    end
  end,
})

require("nvim-ts-autotag").setup()
require("nvim-treesitter.endwise")
require("ts-comments").setup()
