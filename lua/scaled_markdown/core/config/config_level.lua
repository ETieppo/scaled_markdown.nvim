---@class config_level
local config_level = {}

---@param prefix string
---@param level integer
---@return string
function config_level.key(prefix, level) return prefix .. level end

---@param prefix string
---@return string
function config_level.key_pattern(prefix) return '^' .. prefix .. '(%d+)$' end

---@generic C
---@param config_node C
---@param prefix string
---@param level integer
---@return C
function config_level.resolve(config_node, prefix, level)
  return config_node[config_level.key(prefix, level)] or config_node
end

return config_level
