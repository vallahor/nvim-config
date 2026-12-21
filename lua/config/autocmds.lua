local fn = vim.fn
local v = vim.v
local nvim_set_option_value = vim.api.nvim_set_option_value
local nvim_create_augroup = vim.api.nvim_create_augroup
local nvim_create_autocmd = vim.api.nvim_create_autocmd

local init_group = nvim_create_augroup("user_init", { clear = true })

nvim_create_autocmd("TextYankPost", {
  group = init_group,
  callback = function()
    vim.hl.hl_op({ higroup = "VisualYank", timeout = 200, priority = 999 })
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
nvim_create_autocmd("FileType", {
  group = init_group,
  pattern = {
    "gdresource",
    "gdscript",
    "gdshader",
  },
  callback = function(args)
    nvim_set_option_value("expandtab", false, { buf = args.buf })
    nvim_set_option_value("tabstop", 4, { buf = args.buf })
    nvim_set_option_value("shiftwidth", 4, { buf = args.buf })
    nvim_set_option_value("autoindent", true, { buf = args.buf })
    nvim_set_option_value("smartindent", false, { buf = args.buf })
  end,
})

-- Start Godot external-editor IPC server when opened inside a Godot project
local cwd = fn.getcwd()
local fs_stat = vim.uv.fs_stat
local godot_project_path = nil

for _, dir in ipairs({ cwd, vim.fs.dirname(cwd) }) do
  if fs_stat(dir .. "/project.godot") then
    godot_project_path = dir
    break
  end
end

if godot_project_path then
  local is_win = fn.has("win32") == 1
  local mode = is_win and "tcp" or "pipe"
  local addr = is_win and "127.0.0.1:6004" or (godot_project_path .. "/server.pipe")

  local is_server_running = false
  if is_win or fs_stat(addr) then
    local ok, chan = pcall(fn.sockconnect, mode, addr)
    if ok and chan and chan > 0 then
      is_server_running = true
      pcall(fn.chanclose, chan)
    elseif not is_win then
      pcall(vim.uv.fs_unlink, addr)
    end
  end

  if not is_server_running and v.servername ~= addr then
    local ok = pcall(fn.serverstart, addr)
    if ok then
      nvim_create_autocmd("VimLeavePre", {
        group = init_group,
        callback = function()
          pcall(fn.serverstop, addr)
        end,
      })
    end
  end
end
