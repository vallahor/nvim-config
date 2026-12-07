vim.pack.add({
  "https://codeberg.org/ziglang/zig.vim",
})

vim.g.zig_fmt_parse_errors = 0
vim.g.zig_fmt_autosave = 1

local zig_group = vim.api.nvim_create_augroup("UserZig", { clear = true })

local function apply_sync_code_action(bufnr, kind)
  local clients = vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/codeAction" })
  if #clients == 0 then
    return
  end

  local params = vim.lsp.util.make_range_params(0, clients[1].offset_encoding)
  params.context = { only = { kind }, diagnostics = {} }

  local results = vim.lsp.buf_request_sync(bufnr, "textDocument/codeAction", params, 1000)
  if not results then
    return
  end

  for client_id, res in pairs(results) do
    local client = vim.lsp.get_client_by_id(client_id)
    local enc = client and client.offset_encoding or "utf-16"
    for _, action in ipairs(res.result or {}) do
      if action.edit then
        vim.lsp.util.apply_workspace_edit(action.edit, enc)
      elseif action.command and client then
        client:exec_cmd(action.command, { bufnr = bufnr })
      end
    end
  end
end

vim.api.nvim_create_autocmd("BufWritePre", {
  group = zig_group,
  pattern = { "*.zig", "*.zon" },
  callback = function(ev)
    apply_sync_code_action(ev.buf, "source.fixAll")
    apply_sync_code_action(ev.buf, "source.organizeImports")
  end,
})
