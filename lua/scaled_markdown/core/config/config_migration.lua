---@class config_migration
---@field LEGACY_COLORS_KEY string
local config_migration = { LEGACY_COLORS_KEY = 'colors' }

---@param config table<string, any>
---@param path string[]
---@return table<string, any>
local function ensure_node(config, path)
  local node = config
  for _, key in ipairs(path) do
    node[key] = node[key] or {}
    node = node[key]
  end
  return node
end

---@param config table<string, any>
---@param path string[]
---@param key string
---@param value any
function config_migration.set_missing(config, path, key, value)
  if value == nil then return end
  local node = ensure_node(config, path)
  if node[key] == nil then node[key] = value end
end

---@param config table<string, any>
---@param legacy_key string
---@param path string[]
---@param key string
function config_migration.move(config, legacy_key, path, key)
  config_migration.set_missing(config, path, key, config[legacy_key])
  config[legacy_key] = nil
end

---@param config table<string, any>
---@param legacy_key string
---@param key string
function config_migration.rename_in_tree(config, legacy_key, key)
  if config[legacy_key] ~= nil then
    if config[key] == nil then config[key] = config[legacy_key] end
    config[legacy_key] = nil
  end
  for _, value in pairs(config) do
    if type(value) == 'table' and not vim.islist(value) then
      config_migration.rename_in_tree(value, legacy_key, key)
    end
  end
end

return config_migration
