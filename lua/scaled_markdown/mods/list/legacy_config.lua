local config_migration = require 'scaled_markdown.core.config.config_migration'
local level_config = require 'scaled_markdown.mods.list.level_config'

---@class list_legacy_config
local legacy_config = {}

---@param user_config ListConfigProps
---@return ListConfigProps
function legacy_config.migrate(user_config)
  local bullets = user_config.bullets
  user_config.bullets = nil
  if not bullets or #bullets == 0 then return user_config end
  local level_count = math.max(#bullets, level_config.DEFAULT_LEVEL_COUNT)
  for level = 1, level_count do
    config_migration.set_missing(
      user_config,
      { level_config.key(level) },
      'icon',
      bullets[(level - 1) % #bullets + 1]
    )
  end
  return user_config
end

return legacy_config
