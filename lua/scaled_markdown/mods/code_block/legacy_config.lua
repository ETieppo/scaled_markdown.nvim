local language_config =
  require 'scaled_markdown.mods.code_block.language_config'
local config_migration = require 'scaled_markdown.core.config.config_migration'

local DIAGRAM_KEY = 'diagram'

---@class CodeBlockRootLegacyConfigProps: ConfigProps
---@field diagrams? table<string, CodeBlockDiagramProps>

---@class code_block_legacy_config
local legacy_config = {}

---@param user_config CodeBlockConfigProps
---@param root_user_config CodeBlockRootLegacyConfigProps
---@return CodeBlockConfigProps
function legacy_config.migrate(user_config, root_user_config)
  for _, diagram in pairs(root_user_config.diagrams or {}) do
    config_migration.set_missing(user_config, {}, DIAGRAM_KEY, diagram)
  end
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
