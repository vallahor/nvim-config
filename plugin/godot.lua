vim.pack.add({ "https://github.com/habamax/vim-godot" })

-- vim_godot.{bat|sh}: {file} {line} {col}
-- batch file to run as the external editor
-- @echo off
-- setlocal
-- set FILE=%1
-- set LINE=%2
-- set COL=%3
-- set "FILE=%FILE:\=/%"

-- set SERVER=127.0.0.1:6004

-- netstat -ano | findstr :6004 >nul
-- if %ERRORLEVEL% NEQ 0 (
--     start C:\apps\neovide\neovide.exe --no-vsync -- +":e %FILE%" +":call cursor(%LINE%,%COL%)"
-- ) else (
--     nvim --server %SERVER% --remote-send "<esc>:e %FILE%<cr>:call cursor(%LINE%,%COL%)<cr>"
-- )
-- endlocal

-- if true then
--   return
-- end

-- paths to check for project.godot file
local fn = vim.fn
local nvim_create_augroup = vim.api.nvim_create_augroup
local nvim_create_autocmd = vim.api.nvim_create_autocmd
local godot_group = nvim_create_augroup("UserGodot", { clear = true })

nvim_create_autocmd("FileType", {
  group = godot_group,
  pattern = { "gdscript", "gdresource", "gdshader" },
  callback = function(ev)
    local buf_opt = vim.bo[ev.buf]
    buf_opt.expandtab = false
    buf_opt.tabstop = 4
    buf_opt.shiftwidth = 4
    buf_opt.autoindent = true
    buf_opt.smartindent = false
  end,
})

local v = vim.v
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
        group = godot_group,
        callback = function()
          pcall(fn.serverstop, addr)
        end,
      })
    end
  end
end
