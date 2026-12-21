local cmd = vim.cmd
local fn = vim.fn
local keymap_set = vim.keymap.set
local nvim_set_option_value = vim.api.nvim_set_option_value
local nvim_create_autocmd = vim.api.nvim_create_autocmd

local init_group = vim.api.nvim_create_augroup("user_init", { clear = true })

-- close quickfix menu after selecting choice
nvim_create_autocmd("FileType", {
  group = init_group,
  pattern = { "qf" },
  callback = function(args)
    local function enter_and_close()
      cmd.cc(fn.line("."))
      cmd.cclose()
    end
    keymap_set("n", { "<cr>", "o" }, enter_and_close, { buf = args.buf })
    keymap_set("n", { "q", "<esc>" }, cmd.cclose, { buf = args.buf })
  end,
})

nvim_create_autocmd("FileType", {
  group = init_group,
  pattern = {
    "css",
    "javascript",
    "json",
    "typescript",
    "typescriptreact",
  },
  callback = function(args)
    if not vim.b[args.buf].editorconfig then
      nvim_set_option_value("shiftwidth", 2, { buf = args.buf })
      nvim_set_option_value("tabstop", 2, { buf = args.buf })
    end
  end,
})

nvim_create_autocmd("FileType", {
  group = init_group,
  pattern = {
    "html",
    "lua",
    "svelte",
  },
  callback = function(args)
    nvim_set_option_value("shiftwidth", 2, { buf = args.buf })
    nvim_set_option_value("tabstop", 2, { buf = args.buf })
  end,
})

local function set_gdscript_highlights()
  vim.api.nvim_set_hl(0, "@attribute.gdscript", { fg = "#96674E" })
  vim.api.nvim_set_hl(0, "@string.special.url.gdscript", { fg = "#9B668F" })
end

set_gdscript_highlights()
nvim_create_autocmd("ColorScheme", {
  group = init_group,
  callback = set_gdscript_highlights,
})
