local config_level = require 'scaled_markdown.core.config.config_level'

local LEVEL_KEY_PREFIX = 'l'

---@class list_level_config
---@field DEFAULT_LEVEL_COUNT integer
---@field KEY_PATTERN string
local level_config = {
  DEFAULT_LEVEL_COUNT = 4,
  KEY_PATTERN = config_level.key_pattern(LEVEL_KEY_PREFIX),
}

---@param level integer
---@return string
function level_config.key(level)
  return config_level.key(LEVEL_KEY_PREFIX, level)
end

---@param mod_config ListConfigProps
---@return integer
local function count_levels(mod_config)
  local level_count = 0
  for key in pairs(mod_config) do
    local level = tonumber(tostring(key):match(level_config.KEY_PATTERN))
    if level then level_count = math.max(level_count, level) end
  end
  return level_count
end

---@param mod_config ListConfigProps
---@param depth integer
---@return ListLevelProps
function level_config.resolve(mod_config, depth)
  local level_count = count_levels(mod_config)
  if level_count == 0 then return mod_config end
  return config_level.resolve(
    mod_config,
    LEVEL_KEY_PREFIX,
    (depth - 1) % level_count + 1
  )
end

return level_config
