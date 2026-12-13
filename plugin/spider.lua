-- Lua patterns are byte-based: `%w`/`%l` do not match UTF-8 bytes (á, ç, ã...),
-- so accented words were split. Treat any non-ASCII byte as a lowercase letter.
-- Byte offsets match nvim columns, so the rest of spider keeps working.
local U = "\128-\255"
local LOWER = "[%l" .. U .. "]"
local WORD = "%w" .. U

local function subword_patterns(backwards)
  return {
    "%d+",
    backwards and (LOWER .. "+%u?") or ("%u?" .. LOWER .. "+"),
    "%u%u+",
    "%f[" .. WORD .. "]%u+%f[^" .. WORD .. "]",
    "%p+",
    "%p",
  }
end

local patterns = {
  forward = { customPatterns = { patterns = subword_patterns(false), overrideDefault = true } },
  backward = { customPatterns = { patterns = subword_patterns(true), overrideDefault = true } },
}

local spider_mod = nil
local function get_spider()
  if spider_mod then
    return spider_mod
  end

  vim.pack.add({ "https://github.com/chrisgrieser/nvim-spider" })
  local spider = require("spider")
  spider.setup({
    skipInsignificantPunctuation = false,
    consistentOperatorPending = false,
    subwordMovement = true,
  })

  spider_mod = spider
  return spider
end

---@type any
local custom = {
  subwordMovement = false,
  customPatterns = { "[%w_%-" .. U .. "]+", "[!\"#$%%&'()%*+,.%/:;<=>?@%[%]\\%^`{|}~]" },
}

-- "e"/"ge" can land on the last byte of a multibyte char: move to its first byte.
local function motion(key, opts)
  get_spider().motion(key, opts)
  if (key == "e" or key == "ge") and not vim.api.nvim_get_mode().mode:find("^no") then
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local line = vim.api.nvim_get_current_line()
    local start = vim.str_utf_start(line, col + 1)
    if start ~= 0 then
      vim.api.nvim_win_set_cursor(0, { row, col + start })
    end
  end
end

vim.keymap.set({ "n", "o", "x" }, "w", function()
  motion("w", patterns.forward)
end)
vim.keymap.set({ "n", "o", "x" }, "e", function()
  motion("e", patterns.forward)
end)
vim.keymap.set({ "n", "o", "x" }, "b", function()
  motion("b", patterns.backward)
end)
vim.keymap.set({ "n", "o", "x" }, "q", function()
  motion("ge", patterns.backward)
end)

vim.keymap.set({ "n", "o", "x" }, "W", function()
  motion("w", custom)
end)
vim.keymap.set({ "n", "o", "x" }, "E", function()
  motion("e", custom)
end)
vim.keymap.set({ "n", "o", "x" }, "B", function()
  motion("b", custom)
end)
vim.keymap.set({ "n", "o", "x" }, "Q", function()
  motion("ge", custom)
end)

-- set "Q" to default "q"
vim.keymap.set("n", "R", "q")
-- vim.keymap.set({ "n", "x", "v" }, "q", "r")

local textobjs_mod = nil
local function get_various_textobjs()
  if textobjs_mod then
    return textobjs_mod
  end

  vim.pack.add({ "https://github.com/chrisgrieser/nvim-various-textobjs" })
  local various_textobjs = require("various-textobjs")
  ---@diagnostic disable-next-line: param-type-mismatch, missing-fields
  various_textobjs.setup({
    keymaps = {
      useDefaults = false,
    },
    notify = {
      whenObjectNotFound = false,
    },
  })

  textobjs_mod = various_textobjs
  return various_textobjs
end

vim.keymap.set({ "o", "x" }, "aw", function()
  get_various_textobjs().subword("outer")
end, { silent = true })

vim.keymap.set({ "o", "x" }, "iw", function()
  get_various_textobjs().subword("inner")
end, { silent = true })
