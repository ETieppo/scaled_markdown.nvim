local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local legacy_config = require 'scaled_markdown.mods.heading.legacy_config'
local level_config = require 'scaled_markdown.mods.heading.level_config'

---@type ModConfigSchemaProps
local HEADING_CONFIG_SCHEMA = {
  axes = {
    { keys = level_config.keys() },
    { keys = vim.tbl_values(RENDERER_ENUM) },
  },
  migrate = legacy_config.migrate,
}

return HEADING_CONFIG_SCHEMA
