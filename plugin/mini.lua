local mini_group = vim.api.nvim_create_augroup("UserMini", { clear = true })

local function set_mini_highlights()
  local hl = vim.api.nvim_set_hl
  hl(0, "MiniIconsAzure", { fg = "#51a0cf" })
  hl(0, "MiniIconsBlue", { fg = "#51a0cf" })
  hl(0, "MiniIconsCyan", { fg = "#00bfff" })
  hl(0, "MiniIconsGreen", { fg = "#8fbc8f" })
  hl(0, "MiniIconsGrey", { fg = "#9e9e9e" })
  hl(0, "MiniIconsOrange", { fg = "#d18b5f" })
  hl(0, "MiniIconsPurple", { fg = "#9b59b6" })
  hl(0, "MiniIconsRed", { fg = "#cc6666" })
  hl(0, "MiniIconsWhite", { fg = "#ffffff" })
  hl(0, "MiniIconsYellow", { fg = "#f0c674" })

  hl(0, "MiniPickBorder", { link = "FloatBorder" })
  hl(0, "MiniPickBorderBusy", { link = "FloatBorder" })
  hl(0, "MiniPickBorderText", { link = "TabLineActive" })
  hl(0, "MiniPickCursor", { link = "CursorLine" })
  hl(0, "MiniPickHeader", { link = "TabLineActive" })
  hl(0, "MiniPickIconDirectory", { link = "MiniIndentscopeSymbol" })
  hl(0, "MiniPickIconFile", { link = "FloatNormal" })
  hl(0, "MiniPickMatchCurrent", { link = "CursorLine" })
  hl(0, "MiniPickMatchMarked", { link = "MiniIndentscopeSymbol" })
  hl(0, "MiniPickMatchRanges", { link = "CurSearch" })
  hl(0, "MiniPickNormal", { link = "FloatNormal" })
  hl(0, "MiniPickPreviewLine", { link = "CursorLine" })
  hl(0, "MiniPickPreviewRegion", { link = "CurSearch" })
  hl(0, "MiniPickPrompt", { link = "FloatNormal" })
  hl(0, "MiniPickPromptCaret", { link = "CurSearch" })
  hl(0, "MiniPickPromptPrefix", { link = "TabLineActive" })
end

set_mini_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = mini_group,
  callback = set_mini_highlights,
})

local icons_loaded = false
local function ensure_mini_icons()
  if icons_loaded then
    return
  end
  icons_loaded = true

  vim.pack.add({ "https://github.com/echasnovski/mini.icons" })
  local MiniIcons = require("mini.icons")
  MiniIcons.setup()
  MiniIcons.mock_nvim_web_devicons()

  local devicons = require("nvim-web-devicons")
  local _get_icon = devicons.get_icon
  devicons.get_icon = function(name, ext, opts)
    local icon, hl = _get_icon(name, ext, opts)
    if icon then
      return icon, hl
    end
    local dir_icon, dir_hl = MiniIcons.get("directory", name or "")
    return dir_icon, dir_hl
  end
end

package.preload["nvim-web-devicons"] = function()
  package.preload["nvim-web-devicons"] = nil
  ensure_mini_icons()
  return require("nvim-web-devicons")
end

local mini_pick_mod = nil
local function get_mini_pick()
  if mini_pick_mod then
    return mini_pick_mod
  end

  ensure_mini_icons()
  vim.pack.add({ "https://github.com/echasnovski/mini.pick" })
  local MiniPick = require("mini.pick")

  local function picker_window()
    local height = math.max(1, math.floor(vim.o.lines * 0.8))
    local width = math.max(1, math.floor(vim.o.columns * 0.8))

    return {
      anchor = "NW",
      border = vim.o.winborder ~= "" and vim.o.winborder or "rounded",
      height = height,
      width = width,
      row = math.floor((vim.o.lines - height) / 2),
      col = math.floor((vim.o.columns - width) / 2),
    }
  end

  local function get_marked_or_current()
    local matches = MiniPick.get_picker_matches()
    return #matches.marked > 0 and matches.marked or { matches.current }
  end

  local function delete_marked_buffers()
    local errors = {}
    local found_buf = false

    for _, item in ipairs(get_marked_or_current()) do
      if type(item) == "table" and item.bufnr and vim.api.nvim_buf_is_valid(item.bufnr) then
        found_buf = true
        local ok, err = pcall(vim.api.nvim_buf_delete, item.bufnr, {})
        if not ok then
          table.insert(errors, err)
        end
      end
    end

    if #errors > 0 then
      vim.schedule(function()
        vim.notify(table.concat(errors, "\n"), vim.log.levels.ERROR, { title = "Delete buffers" })
      end)
    end

    return found_buf
  end

  MiniPick.setup({
    mappings = {
      choose = "<CR>",
      move_up = "<Up>",
      move_down = "<Down>",
      scroll_up = "<PageUp>",
      scroll_down = "<PageDown>",
      stop = "<Esc>",
      mark = "<S-Space>",
      mark_all = "<C-a>",
      delete_all = { char = "<C-d>", func = delete_marked_buffers },
    },
    options = {
      content_from_bottom = false,
    },
    window = {
      config = picker_window,
      prompt_caret = "▏",
      prompt_prefix = "",
    },
  })

  mini_pick_mod = MiniPick
  return MiniPick
end

local function map_buffer_picker()
  vim.keymap.set("n", "<Tab>", function()
    get_mini_pick().builtin.buffers()
  end)
end

map_buffer_picker()
vim.api.nvim_create_autocmd("VimEnter", {
  group = mini_group,
  once = true,
  callback = map_buffer_picker,
})
