---@class config_migration
local config_migration = {}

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

return config_migration
