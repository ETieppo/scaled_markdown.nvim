local language_config =
  require 'scaled_markdown.mods.code_block.language_config'
local config_migration = require 'scaled_markdown.core.config.config_migration'

---@class code_block_legacy_config
local legacy_config = {}

---@param user_config CodeBlockConfigProps
---@return CodeBlockConfigProps
function legacy_config.migrate(user_config)
  for language, icon in pairs(user_config.language_icons or {}) do
    config_migration.set_missing(
      user_config,
      { language_config.CONTAINER, language:lower() },
      'icon',
      icon
    )
  end
  config_migration.move(user_config, 'default_language_icon', {
    language_config.CONTAINER,
    language_config.UNKNOWN_LANGUAGE,
  }, 'icon')
  user_config.language_icons = nil
  return user_config
end

return legacy_config
