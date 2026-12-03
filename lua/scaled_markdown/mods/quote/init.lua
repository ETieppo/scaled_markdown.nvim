local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local DEFAULT_QUOTE_CONFIG = require 'scaled_markdown.mods.quote.default_config'
local QUOTE_CONFIG_SCHEMA = require 'scaled_markdown.mods.quote.config_schema'
local QUOTE_QUERY = require 'scaled_markdown.mods.quote.query'
local quote_render = require 'scaled_markdown.mods.quote.render'

---@type ModProps
local QUOTE_MOD = {
  name = 'quote',
  language = LANGUAGE_ENUM.MARKDOWN,
  query = QUOTE_QUERY,
  default_config = DEFAULT_QUOTE_CONFIG,
  config_schema = QUOTE_CONFIG_SCHEMA,
  render = quote_render.render,
  decorate_line_prefix = quote_render.decorate_line_prefix,
}

return QUOTE_MOD
