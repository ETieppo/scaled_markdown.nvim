local LEVEL_KEY_FORMAT = 'l%d'
local LEVEL_KEY_PATTERN = '^l(%d+)$'

---@class list_level_config
---@field DEFAULT_LEVEL_COUNT integer
---@field KEY_PATTERN string
local level_config = { DEFAULT_LEVEL_COUNT = 4, KEY_PATTERN = '^l%d+$' }

---@param level integer
---@return string
function level_config.key(level) return LEVEL_KEY_FORMAT:format(level) end

---@param mod_config ListConfigProps
---@return integer
local function count_levels(mod_config)
  local level_count = 0
  for key in pairs(mod_config) do
    local level = tonumber(tostring(key):match(LEVEL_KEY_PATTERN))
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
  return mod_config[level_config.key((depth - 1) % level_count + 1)]
    or mod_config
end

return level_config
