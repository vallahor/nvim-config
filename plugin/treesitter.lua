local ts_group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true })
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

  vim.cmd.packadd("nvim-treesitter")
  vim.cmd.packadd("ts-comments.nvim")

  enabled_ft = {}
  for _, parser in ipairs(languages) do
    for _, ft in ipairs(vim.treesitter.language.get_filetypes(parser)) do
      enabled_ft[ft] = true
    end
  end

  ts_indentexpr = require("nvim-treesitter").indentexpr
  require("ts-comments").setup()

end

local function install_missing_parsers()
  ensure_treesitter()
  local installed = {}
  for _, parser in ipairs(require("nvim-treesitter").get_installed()) do
    installed[parser] = true
  end

  local missing = {}
  for i = 1, #languages do
    local parser = languages[i]
    if not installed[parser] then
      missing[#missing + 1] = parser
    end
  end

  if #missing > 0 then
    require("nvim-treesitter").install(missing)
  end
end

vim.api.nvim_create_user_command("TSInstallMissing", install_missing_parsers, {
  desc = "Install missing configured Treesitter parsers",
})

vim.api.nvim_create_autocmd("FileType", {
  group = ts_group,
  callback = function(ev)
    local ft = vim.bo[ev.buf].filetype
    if ft == "" or vim.bo[ev.buf].buftype ~= "" then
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
    vim.cmd.packadd("nvim-treesitter-endwise")
    vim.cmd.packadd("nvim-ts-autotag")
    require("nvim-ts-autotag").setup()
    require("nvim-treesitter.endwise")
  end,
})
