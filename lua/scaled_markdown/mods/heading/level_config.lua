local config_level = require 'scaled_markdown.core.config.config_level'

local LEVEL_KEY_PREFIX = 'h'

---@class heading_level_config
---@field MAX_LEVEL integer
local level_config = { MAX_LEVEL = 6 }

---@param level integer
---@return string
function level_config.key(level)
  return config_level.key(LEVEL_KEY_PREFIX, level)
end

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
  return config_level.resolve(mod_config, LEVEL_KEY_PREFIX, level)
end

return level_config
