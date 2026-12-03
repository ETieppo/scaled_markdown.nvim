local LEVEL_KEY_FORMAT = 'h%d'

---@class heading_level_config
---@field MAX_LEVEL integer
local level_config = { MAX_LEVEL = 6 }

---@param level integer
---@return string
function level_config.key(level) return LEVEL_KEY_FORMAT:format(level) end

---@return string[]
function level_config.keys()
  ---@type string[]
  local keys = {}
  for level = 1, level_config.MAX_LEVEL do
    keys[level] = level_config.key(level)
  end
  return keys
end

---@param mod_config HeadingConfigProps
---@param level integer
---@return HeadProps
function level_config.resolve(mod_config, level)
  return mod_config[level_config.key(level)] or mod_config
end

return level_config
