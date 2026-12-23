---@class keys_validation
local keys_validation = {}

---@param value any
---@return boolean
local function is_key(value)
  return value == false or (type(value) == 'string' and value ~= '')
end

---@param name string
---@param keys table<string, string|false>
---@param default_keys table<string, string|false>
function keys_validation.validate(name, keys, default_keys)
  vim.validate(name, keys, 'table')
  for key_name in pairs(default_keys) do
    vim.validate(
      name .. '.' .. key_name,
      keys[key_name],
      is_key,
      'a key or false'
    )
  end
end

return keys_validation
