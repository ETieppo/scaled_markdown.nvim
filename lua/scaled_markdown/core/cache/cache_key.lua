local KEY_SEPARATOR = '\31'

---@class cache_key
local cache_key = {}

---@param parts (string|number)[]
---@return string
function cache_key.join(parts) return table.concat(parts, KEY_SEPARATOR) end

return cache_key
