local lsp_group = vim.api.nvim_create_augroup("UserLsp", { clear = true })

local mason_servers = {
  "basedpyright",
  "clangd",
  "emmylua_ls",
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
}

local mason_formatters = {
  "gdscript-formatter",
  "prettier",
  "prettierd",
  "ruff",
  "rustywind",
  "stylua",
}

-- Static capabilities matching blink.cmp so LSP setup does not force-load blink.cmp before InsertEnter.
local blink_capabilities = {
  textDocument = {
    completion = {
      completionItem = {
        commitCharactersSupport = false,
        deprecatedSupport = true,
        documentationFormat = { "markdown", "plaintext" },
        insertReplaceSupport = true,
        insertTextModeSupport = { valueSet = { 1 } },
        labelDetailsSupport = true,
        preselectSupport = false,
        resolveSupport = {
          properties = { "documentation", "detail", "additionalTextEdits", "command", "data" },
        },
        snippetSupport = true,
        tagSupport = { valueSet = { 1 } },
      },
      completionList = {
        itemDefaults = { "commitCharacters", "editRange", "insertTextFormat", "insertTextMode", "data" },
      },
      contextSupport = true,
      insertTextMode = 1,
    },
  },
}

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

local lsp_loaded = false
local function setup_lsp()
  if lsp_loaded then
    return
  end
  lsp_loaded = true

  vim.cmd.packadd("nvim-lspconfig")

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

  vim.lsp.config("*", {
    capabilities = vim.tbl_deep_extend("force", vim.lsp.protocol.make_client_capabilities(), blink_capabilities),
  })

  local config_root = vim.fs.normalize(vim.fn.stdpath("config"))
  local projects_root = vim.fs.normalize(vim.fn.expand("~/projects"))
  local pack_opt_dir = vim.fn.stdpath("data") .. "/site/pack/core/opt"
  local lspconfig_lua = vim.api.nvim_get_runtime_file("lua/lspconfig", false)[1]

  vim.lsp.config("emmylua_ls", {
    before_init = function(_, config)
      local library = { vim.env.VIMRUNTIME }
      local root = config.root_dir and vim.fs.normalize(config.root_dir) or ""
      if
        root == config_root
        or vim.startswith(root, config_root .. "/")
        or vim.startswith(root, projects_root .. "/")
      then
        library[#library + 1] = pack_opt_dir
        if lspconfig_lua then
          library[#library + 1] = lspconfig_lua
        end
      end
      config.settings = vim.tbl_deep_extend("force", config.settings or {}, {
        emmylua = {
          workspace = {
            library = library,
          },
        },
      })
    end,
    settings = {
      emmylua = {
        runtime = {
          version = "LuaJIT",
        },
        workspace = {
          library = { vim.env.VIMRUNTIME },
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

  vim.lsp.document_color.enable(true, nil, { style = "● " })
  vim.lsp.semantic_tokens.enable(false)

  local enabled_servers = vim.list_extend({ "gdscript", "nushell" }, mason_servers)
  vim.lsp.enable(enabled_servers)

  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.api.nvim_buf_is_loaded(buf)
      and vim.bo[buf].filetype ~= ""
      and #vim.lsp.get_clients({ bufnr = buf }) == 0
    then
      vim.api.nvim_exec_autocmds("FileType", {
        group = "nvim.lsp.enable",
        buffer = buf,
        modeline = false,
      })
    end
  end
end

vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
  group = lsp_group,
  once = true,
  callback = function()
    vim.schedule(setup_lsp)
  end,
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

local mason_loaded = false
local mason_cmds = {
  "Mason",
  "MasonUpdate",
  "MasonInstall",
  "MasonUninstall",
  "MasonUninstallAll",
  "MasonLog",
}

local function setup_mason()
  if mason_loaded then
    return
  end
  mason_loaded = true

  for _, name in ipairs(mason_cmds) do
    pcall(vim.api.nvim_del_user_command, name)
  end

  setup_lsp()
  vim.cmd.packadd("conform.nvim")
  vim.cmd.packadd("mason.nvim")
  require("mason").setup()

  vim.cmd.packadd("mason-lspconfig.nvim")
  require("mason-lspconfig").setup({
    ensure_installed = mason_servers,
    automatic_enable = {
      exclude = { "ruff" },
    },
  })

  vim.cmd.packadd("mason-conform.nvim")
  require("mason-conform").setup({
    ensure_installed = mason_formatters,
  })
end

for _, name in ipairs(mason_cmds) do
  vim.api.nvim_create_user_command(name, function(opts)
    setup_mason()
    local cmd_str = name .. (opts.bang and "!" or "") .. (opts.args ~= "" and (" " .. opts.args) or "")
    vim.cmd(cmd_str)
  end, { nargs = "*", bang = true })
end
