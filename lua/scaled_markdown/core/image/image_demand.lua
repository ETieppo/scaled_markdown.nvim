---@class image_demand
local image_demand = {}

---@type table<integer, table<string, boolean>>
local keys_by_buffer = {}

---@param buf integer
function image_demand.clear(buf) keys_by_buffer[buf] = nil end

---@param buf integer
---@param key string
function image_demand.add(buf, key)
  keys_by_buffer[buf] = keys_by_buffer[buf] or {}
  keys_by_buffer[buf][key] = true
end

---@param key string
---@return boolean
function image_demand.includes(key)
  for buf, keys in pairs(keys_by_buffer) do
    if keys[key] and #vim.fn.win_findbuf(buf) > 0 then return true end
  end
  return false
end

return image_demand
