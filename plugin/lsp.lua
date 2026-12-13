vim.pack.add({ "https://github.com/neovim/nvim-lspconfig" })
local blink_caps_set = false
local function ensure_blink_capabilities()
  if blink_caps_set then
    return
  end
  blink_caps_set = true
  vim.lsp.config("*", {
    capabilities = require("blink.cmp").get_lsp_capabilities(),
  })
end

vim.diagnostic.config({
  update_in_insert = false,
  severity_sort = true,
  virtual_text = {
    prefix = "",
  },
  float = {
    show_header = false,
  },
  signs = {
    linehl = {
      [vim.diagnostic.severity.ERROR] = "DiagnosticLinehlError",
      [vim.diagnostic.severity.WARN] = "DiagnosticLinehlWarn",
      [vim.diagnostic.severity.INFO] = "DiagnosticLinehlInfo",
      [vim.diagnostic.severity.HINT] = "DiagnosticLinehlHint",
    },
    numhl = {
      [vim.diagnostic.severity.ERROR] = "DiagnosticNumhlError",
      [vim.diagnostic.severity.WARN] = "DiagnosticNumhlWarn",
      [vim.diagnostic.severity.INFO] = "DiagnosticNumhlInfo",
      [vim.diagnostic.severity.HINT] = "DiagnosticNumhlHint",
    },
  },
})

local function go_to_definition()
  local from = vim.fn.getpos(".")
  local source_buf = vim.api.nvim_get_current_buf()
  local source_win = vim.api.nvim_get_current_win()
  local tagname = vim.fn.expand("<cword>")
  from[1] = source_buf

  vim.lsp.buf.definition({
    on_list = function(what)
      vim.list.unique(what.items, function(item)
        return ("%s\0%d\0%d"):format(item.filename or "", item.lnum or 0, item.col or 0)
      end)

      vim.fn.setqflist({}, " ", what)

      if #what.items == 1 then
        vim.fn.settagstack(source_win, { items = { { tagname = tagname, from = from } } }, "t")
        vim.cmd("cfirst")
      else
        vim.cmd("botright copen")
      end
    end,
  })
end

local lsp_group = vim.api.nvim_create_augroup("UserLsp", { clear = true })

vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile" }, {
  group = lsp_group,
  once = true,
  callback = ensure_blink_capabilities,
})
vim.api.nvim_create_autocmd("LspAttach", {
  group = lsp_group,
  callback = function(args)
    local opts = { buf = args.buf }
    vim.keymap.set("n", "gd", go_to_definition, opts)
    vim.keymap.set("n", "gi", vim.lsp.buf.implementation, opts)
    vim.keymap.set("n", "<c-a>", vim.lsp.buf.code_action, opts)
    vim.keymap.set("n", "K", function()
      vim.lsp.buf.hover({ silent = true })
    end, opts)
    vim.keymap.set("n", "&", vim.diagnostic.open_float, opts)
    vim.keymap.set("n", "<f2>", vim.lsp.buf.rename, opts)
  end,
})

vim.lsp.enable({ "gdscript", "nushell" })

vim.lsp.document_color.enable(true, nil, { style = "● " })
vim.lsp.semantic_tokens.enable(false)

local emmylua_library = {
  vim.env.VIMRUNTIME,
  vim.fn.stdpath("data") .. "/site/pack/core/opt",
}
local lspconfig_lua = vim.api.nvim_get_runtime_file("lua/lspconfig", false)[1]
if lspconfig_lua then
  emmylua_library[#emmylua_library + 1] = lspconfig_lua
end

vim.lsp.config("emmylua_ls", {
  settings = {
    emmylua = {
      runtime = {
        version = "LuaJIT",
      },
      workspace = {
        library = emmylua_library,
        checkThirdParty = false,
      },
      diagnostics = {
        globals = { "vim" },
      },
    },
  },
})

-- vim.lsp.config("tsgo", {
--   init_options = {
--     hostInfo = "neovim",
--     plugins = {
--       {
--         name = "typescript-svelte-plugin",
--         location = vim.fn.stdpath("data")
--           .. "/mason/packages/svelte-language-server/node_modules/typescript-svelte-plugin",
--         enableForWorkspaceTypeScriptVersions = true,
--       },
--     },
--   },
-- })

local function python_path(root_dir)
  if not root_dir then
    return nil
  end

  local candidates = {
    root_dir .. "/.venv/Scripts/python.exe",
    root_dir .. "/.venv/bin/python",
    root_dir .. "/venv/Scripts/python.exe",
    root_dir .. "/venv/bin/python",
  }

  for _, path in ipairs(candidates) do
    if vim.fn.executable(path) == 1 then
      return path
    end
  end

  local virtual_env = vim.env.VIRTUAL_ENV
  if virtual_env then
    local path = virtual_env .. (vim.fn.has("win32") == 1 and "/Scripts/python.exe" or "/bin/python")
    if vim.fn.executable(path) == 1 then
      return path
    end
  end
end

vim.lsp.config("basedpyright", {
  filetypes = { "python" },
  root_markers = {
    "manage.py",
    "pyrightconfig.json",
    "pyproject.toml",
    "setup.py",
    "setup.cfg",
    "requirements.txt",
    "Pipfile",
    ".git",
  },
  before_init = function(_, config)
    local path = python_path(config.root_dir)
    if path then
      config.settings = vim.tbl_deep_extend("force", config.settings or {}, {
        python = { pythonPath = path },
      })
    end
  end,
  settings = {
    basedpyright = {
      analysis = {
        typeCheckingMode = "basic",
        diagnosticMode = "openFilesOnly",
      },
    },
  },
})

vim.api.nvim_create_autocmd("VimEnter", {
  group = lsp_group,
  once = true,
  callback = function()
    vim.schedule(function()
      ensure_blink_capabilities()
      vim.pack.add({ "https://github.com/mason-org/mason.nvim" })
      require("mason").setup()

      vim.pack.add({ "https://github.com/mason-org/mason-lspconfig.nvim" })
      require("mason-lspconfig").setup({
        ensure_installed = {
          "basedpyright",
          "clangd",
          "emmylua_ls",
          "expert",
          "html",
          "jsonls",
          "rust_analyzer",
          "svelte",
          -- "tsgo",
          "ts_ls",
          "ols",
          "zls",
          "cssls",
          "tailwindcss",
        },
        automatic_enable = {
          exclude = { "ruff" },
        },
      })

      vim.pack.add({ "https://github.com/zapling/mason-conform.nvim" })
      require("mason-conform").setup({
        ensure_installed = {
          "gdscript-formatter",
          "prettier",
          "prettierd",
          "ruff",
          "rustywind",
          "stylua",
        },
      })
    end)
  end,
})
