local galfo_group = vim.api.nvim_create_augroup("UserGalfo", { clear = true })

local function build_highlights(galfo)
  local focused = galfo.get_hex("TablineFocused")
  local fill = galfo.get_hex("TablineFill")
  local diag_error = galfo.get_hex("DiagnosticError")
  local diag_warn = galfo.get_hex("DiagnosticWarn")

  return {
    focused_modified = galfo.derive_hl("TablineFocused", { italic = true }),
    visible_modified = galfo.derive_hl("TablineVisible", { italic = true }),
    sidebar_focused_label = galfo.derive_hl("TablineFocused", {}),
    sidebar_visible_label = galfo.derive_hl("TablineVisible", { fg = focused.fg }),
    sidebar_sep = galfo.derive_hl("WinSeparator", { bg = fill.bg }),
    indicator_sep = galfo.derive_hl("TablineVisible", { bg = fill.bg }),
    focused_diag_error = galfo.derive_hl("TablineFocused", { fg = diag_error.fg }),
    visible_diag_error = galfo.derive_hl("TablineVisible", { fg = diag_error.fg }),
    focused_diag_warn = galfo.derive_hl("TablineFocused", { fg = diag_warn.fg }),
    visible_diag_warn = galfo.derive_hl("TablineVisible", { fg = diag_warn.fg }),
    focused_diag_mod_error = galfo.derive_hl("TablineFocused", { fg = diag_error.fg, italic = true }),
    visible_diag_mod_error = galfo.derive_hl("TablineVisible", { fg = diag_error.fg, italic = true }),
    focused_diag_mod_warn = galfo.derive_hl("TablineFocused", { fg = diag_warn.fg, italic = true }),
    visible_diag_mod_warn = galfo.derive_hl("TablineVisible", { fg = diag_warn.fg, italic = true }),
  }
end

vim.api.nvim_create_autocmd("VimEnter", {
  group = galfo_group,
  once = true,
  callback = function()
    local local_galfo = vim.fn.expand("~/projects/galfo")
    if vim.uv.fs_stat(local_galfo) then
      vim.opt.rtp:prepend(local_galfo)
    else
      vim.cmd.packadd("galfo")
    end

    local galfo = require("galfo")
    local hl = build_highlights(galfo)

    vim.api.nvim_create_autocmd("ColorScheme", {
      group = galfo_group,
      callback = function()
        build_highlights(galfo)
      end,
    })

    galfo.setup({
      base_highlights = {
        visible = { default = "TablineVisible", modified = hl.visible_modified },
        focused = { default = "TablineFocused", modified = hl.focused_modified },
      },
      always_show_path = false,
      indicators = {
        first = { text = "", highlight = hl.indicator_sep },
        last = { text = "", highlight = hl.indicator_sep },
        truncate_left = { text = " 󰁍 ", highlight = hl.indicator_sep },
        truncate_right = { text = " 󰁔 ", highlight = hl.indicator_sep },
      },
      sidebar = {
        highlights = {
          label = { focused = hl.sidebar_focused_label, visible = hl.sidebar_visible_label },
          sep = hl.sidebar_sep,
        },
      },
      icons = {
        enabled = false,
      },
      last_icon_blend = true,
      dynamic = { index = false, diagnostics = false },
      tabs = {
        { static = " " },
        {
          text = function(tab)
            return tab.path .. tab.name
          end,
          highlights = {
            diagnostics = {
              error = {
                focused = { default = hl.focused_diag_error, modified = hl.focused_diag_mod_error },
                visible = { default = hl.visible_diag_error, modified = hl.visible_diag_mod_error },
              },
              warn = {
                focused = { default = hl.focused_diag_warn, modified = hl.focused_diag_mod_warn },
                visible = { default = hl.visible_diag_warn, modified = hl.visible_diag_mod_warn },
              },
            },
          },
        },
        { static = " " },
      },
      on_buf_replaced = function()
        vim.api.nvim_exec_autocmds("User", { pattern = "CursorLineSync" })
      end,
    })

    local map = vim.keymap.set
    map("n", "<home>", galfo.prev_tab, { silent = true })
    map("n", "<end>", galfo.next_tab, { silent = true })
    map("n", "<s-home>", galfo.move_to_begin, { silent = true })
    map("n", "<s-end>", galfo.move_to_end, { silent = true })
    map("n", "<c-home>", galfo.move_tab_left, { silent = true })
    map("n", "<c-end>", galfo.move_tab_right, { silent = true })
    map("n", "<c-s-home>", galfo.move_tab_begin, { silent = true })
    map("n", "<c-s-end>", galfo.move_tab_end, { silent = true })
    map("n", "<c-w>", function()
      galfo.close_tab(0, false)
    end, { silent = true, nowait = true })
    map("n", "<s-bs>", function()
      galfo.close_tab_left(false)
    end, { silent = true, nowait = true })
    map("n", "<s-del>", function()
      galfo.close_tab_right(false)
    end, { silent = true, nowait = true })
    map("n", "<c-s-bs>", function()
      galfo.close_all_tab_left(false)
    end, { silent = true, nowait = true })
    map("n", "<c-s-del>", function()
      galfo.close_all_tab_right(false)
    end, { silent = true, nowait = true })
    map("n", "<c-x>", function()
      galfo.close_tab(0, true)
    end, { silent = true, nowait = true })
    map("n", "<c-s-x>", function()
      galfo.close_all_tabs(false)
    end, { silent = true, nowait = true })
    map("n", "<c-s-n>", function()
      galfo.toggle_pin(0)
    end, { silent = true, nowait = true })
    map("n", "<f7>", function()
      galfo.save_session()
    end, { silent = true, nowait = true })
    map("n", "<f9>", function()
      galfo.load_session()
    end, { silent = true, nowait = true })
  end,
})
