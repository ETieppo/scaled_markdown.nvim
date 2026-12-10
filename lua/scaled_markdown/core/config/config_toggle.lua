---@class config_toggle
local config_toggle = {}

---@param config_node { enabled?: boolean }
---@return boolean
function config_toggle.is_enabled(config_node)
  return config_node.enabled ~= false
end

return config_toggle
