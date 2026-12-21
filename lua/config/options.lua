local g = vim.g
local opt = vim.opt

g.user_guicursor_default = "n:block-Cursor,i-ci-c:block-iCursor,v:block-vCursor"
g.user_guicursor_hidden = g.user_guicursor_default .. ",a:CursorHidden/lCursorHidden"

opt.shiftwidth = 4
opt.tabstop = 4
opt.softtabstop = -1
opt.expandtab = true
opt.smartindent = true
opt.smartcase = true
opt.ignorecase = true
opt.shiftround = true
opt.splitright = true
opt.splitbelow = true
opt.clipboard = "unnamedplus"
opt.pumheight = 10
opt.switchbuf = "useopen,uselast"
opt.shortmess:append("aIcu")
opt.cursorline = true
opt.cino:append("L0,g0,l1,t0,(0,w4,(s,m1")
opt.winborder = "rounded"
opt.isfname:append("(") -- @windows: nextjs and sveltekit folder name pattern
opt.swapfile = false
opt.wrap = false
opt.timeout = false

opt.signcolumn = "no"
opt.relativenumber = true

opt.linespace = 5
g.loaded_matchit = 1
g.loaded_netrw = 1
g.loaded_netrwPlugin = 1
g.loaded_gzip = 1
g.loaded_tarPlugin = 1
g.loaded_zipPlugin = 1
g.loaded_2html_plugin = 1
g.loaded_tutor_mode_plugin = 1
g.loaded_remote_plugins = 1
g.loaded_node_provider = 0
g.loaded_perl_provider = 0
g.loaded_python3_provider = 0
g.loaded_ruby_provider = 0
-- Prevent every built-in ftplugin from creating buffer-local mappings that
-- take precedence over global mappings such as `[` and `]`.
g.no_plugin_maps = 1

-- work around on python default configs
g.python_indent = {
  closed_paren_align_last_line = false,
  continue = 4,
  open_paren = 4,
}

vim.filetype.add({
  extension = {
    gs = "glsl",
    vs = "glsl",
    fs = "glsl",
    scm = "query",
  },
})

local mason_bin = vim.fn.stdpath("data") .. "/mason/bin"
local path_sep = vim.fn.has("win32") == 1 and ";" or ":"
if vim.env.PATH and not vim.env.PATH:find(mason_bin, 1, true) then
  vim.env.PATH = mason_bin .. path_sep .. vim.env.PATH
end
