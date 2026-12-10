local COLOR_KEY_ENUM = require 'scaled_markdown.core.enums.color_key_enum'
local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local config_migration = require 'scaled_markdown.core.config.config_migration'
local level_config = require 'scaled_markdown.mods.heading.level_config'

---@class heading_legacy_config
local legacy_config = {}

---@param config HeadingConfigProps
---@param values any[]?
---@param renderer? RendererEnum
---@param key string
local function spread_by_level(config, values, renderer, key)
  for level, value in ipairs(values or {}) do
    config_migration.set_missing(
      config,
      { level_config.key(level), renderer },
      key,
      value
    )
  end
end

---@param config HeadingConfigProps
---@param styles table<RendererEnum, LegacyHeadingStyleProps>
local function migrate_styles(config, styles)
  for renderer, style in pairs(styles) do
    config_migration.set_missing(config, { renderer }, 'font', style.font)
    config_migration.set_missing(config, { renderer }, 'symbols', style.symbols)
    spread_by_level(config, style.fonts_by_level, renderer, 'font')
    spread_by_level(config, style.rows_by_level, renderer, 'rows')
    spread_by_level(
      config,
      style.line_height_cells_by_level,
      renderer,
      'line_height'
    )
  end
end

---@param user_config HeadingConfigProps
---@return HeadingConfigProps
function legacy_config.migrate(user_config)
  spread_by_level(
    user_config,
    user_config.icons_by_level,
    RENDERER_ENUM.PLAIN,
    'icon'
  )
  spread_by_level(user_config, user_config.line_styles_by_level, nil, 'style')
  migrate_styles(user_config, user_config.styles or {})
  user_config.icons_by_level = nil
  user_config.line_styles_by_level = nil
  user_config.styles = nil
  config_migration.rename_in_tree(
    user_config,
    config_migration.LEGACY_COLORS_KEY,
    COLOR_KEY_ENUM.FOREGROUND
  )
  return user_config
end

return legacy_config
