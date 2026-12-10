local NORMAL_MODE = 'n'
local BUFFER_MAPPING = 1

---@class buffer_keymap
local buffer_keymap = {}

---@param buf integer
---@return BufferKeymapProps
function buffer_keymap.new(buf)
  return { buf = buf, description_by_key = {}, replaced_mapping_by_key = {} }
end

---@param buf integer
---@param key string
---@return table<string, any>
local function read_mapping(buf, key)
  return vim.api.nvim_buf_call(
    buf,
    function() return vim.fn.maparg(key, NORMAL_MODE, false, true) end
  )
end

---@param keymap BufferKeymapProps
---@param key string
---@param description string
---@param action string|function
---@param options? vim.keymap.set.Opts
local function set(keymap, key, description, action, options)
  vim.keymap.set(
    NORMAL_MODE,
    key,
    action,
    vim.tbl_extend(
      'force',
      options or {},
      { buffer = keymap.buf, desc = description }
    )
  )
  keymap.description_by_key[key] = description
end

---@param keymap BufferKeymapProps
---@param key string
---@param description string
---@param action string|function
---@param options? vim.keymap.set.Opts
function buffer_keymap.map(keymap, key, description, action, options)
  local replaced = read_mapping(keymap.buf, key)
  if
    replaced.buffer == BUFFER_MAPPING and not keymap.description_by_key[key]
  then
    keymap.replaced_mapping_by_key[key] = replaced
  end
  set(keymap, key, description, action, options)
end

---@param keymap BufferKeymapProps
---@param key string
---@param description string
---@param action string|function
---@param options? vim.keymap.set.Opts
---@return boolean
function buffer_keymap.map_unmapped(keymap, key, description, action, options)
  if next(read_mapping(keymap.buf, key)) then return false end
  set(keymap, key, description, action, options)
  return true
end

---@param keymap BufferKeymapProps
function buffer_keymap.release(keymap)
  local description_by_key = keymap.description_by_key
  local replaced_mapping_by_key = keymap.replaced_mapping_by_key
  keymap.description_by_key = {}
  keymap.replaced_mapping_by_key = {}
  if not vim.api.nvim_buf_is_valid(keymap.buf) then return end
  vim.api.nvim_buf_call(keymap.buf, function()
    for key, description in pairs(description_by_key) do
      local mapping = vim.fn.maparg(key, NORMAL_MODE, false, true)
      if mapping.buffer == BUFFER_MAPPING and mapping.desc == description then
        vim.keymap.del(NORMAL_MODE, key, { buffer = keymap.buf })
        local replaced = replaced_mapping_by_key[key]
        if replaced then vim.fn.mapset(NORMAL_MODE, false, replaced) end
      end
    end
  end)
end

return buffer_keymap
