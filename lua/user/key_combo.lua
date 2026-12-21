local o = vim.o
local keymap_set = vim.keymap.set
local keymap_del = vim.keymap.del
local nvim_create_augroup = vim.api.nvim_create_augroup
local nvim_create_autocmd = vim.api.nvim_create_autocmd
local nvim_get_current_buf = vim.api.nvim_get_current_buf
local string_byte = string.byte
local string_find = string.find
local string_format = string.format
local string_gsub = string.gsub
local string_sub = string.sub
local table_concat = table.concat

local M = {}

local config = {
  timeout = 100,
}

local saved_opts = nil

local function begin_chord(timeout_ms)
  if saved_opts then
    return
  end
  local orig_timeoutlen = o.timeoutlen
  local orig_ttimeoutlen = o.ttimeoutlen
  saved_opts = {
    showcmd = o.showcmd,
    timeout = o.timeout,
    timeoutlen = orig_timeoutlen,
    ttimeoutlen = orig_ttimeoutlen,
  }
  o.showcmd = false
  o.timeout = true
  o.timeoutlen = timeout_ms or config.timeout
  o.ttimeoutlen = orig_ttimeoutlen >= 0 and orig_ttimeoutlen or orig_timeoutlen
end

local function end_chord()
  if not saved_opts then
    return
  end
  local opts = saved_opts
  saved_opts = nil
  o.showcmd = opts.showcmd
  o.timeout = opts.timeout
  o.timeoutlen = opts.timeoutlen
  o.ttimeoutlen = opts.ttimeoutlen
end

local group = nvim_create_augroup("KeyCombo", { clear = true })
nvim_create_autocmd("ModeChanged", {
  group = group,
  callback = end_chord,
})

local function normalize_key(k)
  if k == " " then
    return "<Space>"
  elseif k == "|" then
    return "<Bar>"
  elseif k == "<" then
    return "<lt>"
  end
  return k
end

local function split_keys(lhs)
  if type(lhs) == "table" then
    local keys = {}
    for i = 1, #lhs do
      keys[i] = normalize_key(lhs[i])
    end
    return keys
  end

  local keys = {}
  local i = 1
  local len = #lhs
  while i <= len do
    local b = string_byte(lhs, i)
    if b == 60 then -- '<'
      local close = string_find(lhs, ">", i + 1, true)
      local next_open = string_find(lhs, "<", i + 1, true)
      local token = close and close > i + 1 and (not next_open or next_open > close) and string_sub(lhs, i, close)
      if token and not string_find(token, "%s") then
        keys[#keys + 1] = token
        i = close + 1
      else
        keys[#keys + 1] = "<lt>"
        i = i + 1
      end
    else
      local clen = 1
      if b >= 0xF0 then
        clen = 4
      elseif b >= 0xE0 then
        clen = 3
      elseif b >= 0xC0 then
        clen = 2
      end
      keys[#keys + 1] = normalize_key(string_sub(lhs, i, i + clen - 1))
      i = i + clen
    end
  end
  return keys
end

local function encode_hex(s)
  return (string_gsub(s, ".", function(c)
    return string_format("%02x", string_byte(c))
  end))
end

local function seq_id(seq)
  local parts = {}
  for i = 1, #seq do
    parts[i] = encode_hex(seq[i])
  end
  return table_concat(parts, "_")
end

local function wait_plug(seq)
  return "<Plug>(kc-w:" .. seq_id(seq) .. ")"
end

local function raw_plug(seq)
  return "<Plug>(kc-r:" .. seq_id(seq) .. ")"
end

local function chord_id(keys)
  local sorted = {}
  for i = 1, #keys do
    sorted[i] = keys[i]
  end
  table.sort(sorted)
  return seq_id(sorted)
end

local function rhs_plug(id)
  return "<Plug>(kc-rhs:" .. id .. ")"
end

local function unique_permutations(keys)
  local results = {}
  local seen = {}
  local used = {}
  local cur = {}
  local n = #keys

  local function dfs(depth)
    if depth > n then
      local sig = table_concat(cur, "\0")
      if not seen[sig] then
        seen[sig] = true
        local copy = {}
        for i = 1, n do
          copy[i] = cur[i]
        end
        results[#results + 1] = copy
      end
      return
    end
    for i = 1, n do
      if not used[i] then
        used[i] = true
        cur[depth] = keys[i]
        dfs(depth + 1)
        used[i] = false
      end
    end
  end

  dfs(1)
  return results
end

-- scopes[scope_key] = { mode, bufnr, chords = { [id] = entry }, mapped_lhs = {} }
local scopes = {}

local function resolve_buf(buf_opt)
  if buf_opt == true or buf_opt == 0 then
    return nvim_get_current_buf()
  elseif type(buf_opt) == "number" then
    return buf_opt
  end
  return nil
end

local function scope_key(mode, bufnr)
  return mode .. ":" .. (bufnr or "g")
end

local function rebuild_scope(sk)
  local scope = scopes[sk]
  if not scope then
    return
  end

  local mode = scope.mode
  local bufnr = scope.bufnr
  local del_opts = bufnr and { buf = bufnr } or nil

  for i = 1, #scope.mapped_lhs do
    pcall(keymap_del, mode, scope.mapped_lhs[i], del_opts)
  end
  scope.mapped_lhs = {}

  if next(scope.chords) == nil then
    scopes[sk] = nil
    return
  end

  local silent_internal = mode ~= "c"
  local raw_opts = { silent = silent_internal, buf = bufnr }
  local expr_opts = { expr = true, remap = true, silent = silent_internal, buf = bufnr }

  local function add_map(lhs, rhs, map_opts)
    keymap_set(mode, lhs, rhs, map_opts)
    scope.mapped_lhs[#scope.mapped_lhs + 1] = lhs
  end

  local root = { children = {} }

  for id, entry in pairs(scope.chords) do
    local r_plug = rhs_plug(id)
    local opts = entry.opts
    add_map(r_plug, entry.rhs, {
      remap = opts.remap or false,
      expr = opts.expr or false,
      silent = opts.silent ~= nil and opts.silent or silent_internal,
      buf = bufnr,
      desc = opts.desc,
    })

    local entry_timeout = opts.timeout or config.timeout
    local perms = unique_permutations(entry.keys)
    for i = 1, #perms do
      local seq = perms[i]
      local node = root
      for j = 1, #seq do
        local k = seq[j]
        local child = node.children[k]
        if not child then
          local prefix = {}
          for p = 1, j do
            prefix[p] = seq[p]
          end
          child = { seq = prefix, children = {} }
          node.children[k] = child
        end
        if not child.timeout or entry_timeout > child.timeout then
          child.timeout = entry_timeout
        end
        node = child
      end
      node.rhs_plug = r_plug
    end
  end

  local function emit(node, parent_wait)
    local has_children = next(node.children) ~= nil
    local seq = node.seq
    local last_key = seq[#seq]
    local lhs = parent_wait and (parent_wait .. last_key) or last_key

    if not has_children then
      local target = node.rhs_plug
      add_map(lhs, function()
        end_chord()
        return target
      end, expr_opts)
      return
    end

    local w_plug = wait_plug(seq)
    if not parent_wait then
      local timeout_ms = node.timeout
      add_map(lhs, function()
        begin_chord(timeout_ms)
        return w_plug
      end, expr_opts)
    else
      add_map(lhs, function()
        return w_plug
      end, expr_opts)
    end

    local cancel_target = node.rhs_plug
    if not cancel_target then
      cancel_target = raw_plug(seq)
      add_map(cancel_target, table_concat(seq), raw_opts)
    end
    add_map(w_plug, function()
      end_chord()
      return cancel_target
    end, expr_opts)

    for _, child in pairs(node.children) do
      emit(child, w_plug)
    end
  end

  for _, child in pairs(root.children) do
    emit(child, nil)
  end
end

---@param opts? { timeout?: integer }
function M.setup(opts)
  if opts and opts.timeout then
    config.timeout = opts.timeout
  end
end

---@param modes string|string[]
---@param lhs string|string[]
---@param rhs string|function
---@param opts? { timeout?: integer, remap?: boolean, expr?: boolean, silent?: boolean, buf?: boolean|integer, buffer?: boolean|integer, desc?: string }
function M.map(modes, lhs, rhs, opts)
  local keys = split_keys(lhs)
  if #keys < 2 then
    error("key_combo.map requires at least 2 keys, got: " .. vim.inspect(lhs))
  end
  opts = opts or {}
  local bufnr = resolve_buf(opts.buf ~= nil and opts.buf or opts.buffer)
  local id = chord_id(keys)
  local mode_list = type(modes) == "table" and modes or { modes }

  for i = 1, #mode_list do
    local mode = mode_list[i]
    local sk = scope_key(mode, bufnr)
    local scope = scopes[sk]
    if not scope then
      scope = { mode = mode, bufnr = bufnr, chords = {}, mapped_lhs = {} }
      scopes[sk] = scope
    end
    scope.chords[id] = { keys = keys, rhs = rhs, opts = opts }
    rebuild_scope(sk)
  end
end

---@param modes string|string[]
---@param lhs string|string[]
---@param opts? { buf?: boolean|integer, buffer?: boolean|integer }
function M.unmap(modes, lhs, opts)
  local keys = split_keys(lhs)
  local bufnr = resolve_buf(opts and (opts.buf ~= nil and opts.buf or opts.buffer))
  local id = chord_id(keys)
  local mode_list = type(modes) == "table" and modes or { modes }

  end_chord()
  for i = 1, #mode_list do
    local sk = scope_key(mode_list[i], bufnr)
    local scope = scopes[sk]
    if scope and scope.chords[id] then
      scope.chords[id] = nil
      rebuild_scope(sk)
    end
  end
end

function M.clear()
  end_chord()
  local keys = {}
  for sk in pairs(scopes) do
    keys[#keys + 1] = sk
  end
  for i = 1, #keys do
    local sk = keys[i]
    scopes[sk].chords = {}
    rebuild_scope(sk)
  end
end

return M
