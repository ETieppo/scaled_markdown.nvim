local config_migration = require 'scaled_markdown.core.config.config_migration'

local LEGACY_COLORS_KEY = 'colors'

---@class table_legacy_config
local legacy_config = {}

---@param user_config TableConfigProps
---@return TableConfigProps
function legacy_config.migrate(user_config)
  if user_config.row_underline then
    config_migration.move(
      user_config.row_underline,
      LEGACY_COLORS_KEY,
      {},
      'fg'
    )
  end
  if user_config.row_stripes then
    config_migration.move(user_config.row_stripes, LEGACY_COLORS_KEY, {}, 'bg')
  end
  config_migration.move(user_config, LEGACY_COLORS_KEY, {}, 'fg')
  return user_config
end

return legacy_config
