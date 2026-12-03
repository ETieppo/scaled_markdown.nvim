local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local LIST_CONFIG_SCHEMA = require 'scaled_markdown.mods.list.config_schema'
local DEFAULT_LIST_CONFIG = require 'scaled_markdown.mods.list.default_config'
local LIST_QUERY = require 'scaled_markdown.mods.list.query'
local list_highlight = require 'scaled_markdown.mods.list.highlight'
local list_render = require 'scaled_markdown.mods.list.render'

---@type ModProps
local LIST_MOD = {
  name = 'list',
  language = LANGUAGE_ENUM.MARKDOWN,
  query = LIST_QUERY,
  config_schema = LIST_CONFIG_SCHEMA,
  default_config = DEFAULT_LIST_CONFIG,
  highlights = list_highlight.DEFINITIONS,
  render = list_render.render,
}

return LIST_MOD
