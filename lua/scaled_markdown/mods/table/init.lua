local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local DEFAULT_TABLE_CONFIG = require 'scaled_markdown.mods.table.default_config'
local TABLE_CONFIG_SCHEMA = require 'scaled_markdown.mods.table.config_schema'
local TABLE_QUERY = require 'scaled_markdown.mods.table.query'
local table_highlight = require 'scaled_markdown.mods.table.highlight'
local table_render = require 'scaled_markdown.mods.table.render'

---@type ModProps
local TABLE_MOD = {
  name = 'table',
  language = LANGUAGE_ENUM.MARKDOWN,
  query = TABLE_QUERY,
  default_config = DEFAULT_TABLE_CONFIG,
  config_schema = TABLE_CONFIG_SCHEMA,
  highlights = table_highlight.build_definitions,
  render = table_render.render,
}

return TABLE_MOD
