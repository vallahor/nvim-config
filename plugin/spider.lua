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
    customPatterns = {
      patterns = {
        "%p",
      },
      overrideDefault = false,
    },
  })

  spider_mod = spider
  return spider
end

---@type any
local custom = {
  subwordMovement = false,
  customPatterns = { "[%w_%-]+", "[!\"#$%%&'()%*+,.%/:;<=>?@%[%]\\%^`{|}~]" },
}

vim.keymap.set({ "n", "o", "x" }, "w", function()
  get_spider().motion("w")
end)
vim.keymap.set({ "n", "o", "x" }, "e", function()
  get_spider().motion("e")
end)
vim.keymap.set({ "n", "o", "x" }, "b", function()
  get_spider().motion("b")
end)
vim.keymap.set({ "n", "o", "x" }, "q", function()
  get_spider().motion("ge")
end)

vim.keymap.set({ "n", "o", "x" }, "W", function()
  get_spider().motion("w", custom)
end)
vim.keymap.set({ "n", "o", "x" }, "E", function()
  get_spider().motion("e", custom)
end)
vim.keymap.set({ "n", "o", "x" }, "B", function()
  get_spider().motion("b", custom)
end)
vim.keymap.set({ "n", "o", "x" }, "Q", function()
  get_spider().motion("ge", custom)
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
