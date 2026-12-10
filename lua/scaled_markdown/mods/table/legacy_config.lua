local COLOR_KEY_ENUM = require 'scaled_markdown.core.enums.color_key_enum'
local config_migration = require 'scaled_markdown.core.config.config_migration'

---@class table_legacy_config
local legacy_config = {}

---@param user_config TableConfigProps
---@return TableConfigProps
function legacy_config.migrate(user_config)
  if user_config.row_underline then
    config_migration.move(
      user_config.row_underline,
      config_migration.LEGACY_COLORS_KEY,
      {},
      COLOR_KEY_ENUM.FOREGROUND
    )
  end
  if user_config.row_stripes then
    config_migration.move(
      user_config.row_stripes,
      config_migration.LEGACY_COLORS_KEY,
      {},
      COLOR_KEY_ENUM.BACKGROUND
    )
  end
  config_migration.move(
    user_config,
    config_migration.LEGACY_COLORS_KEY,
    {},
    COLOR_KEY_ENUM.FOREGROUND
  )
  return user_config
end

return legacy_config
