local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local DEFAULT_HEADING_CONFIG =
  require 'scaled_markdown.mods.heading.default_config'
local HEADING_QUERY = require 'scaled_markdown.mods.heading.query'
local art_store = require 'scaled_markdown.mods.heading.art_store'
local heading_highlight = require 'scaled_markdown.mods.heading.highlight'
local HEADING_CONFIG_SCHEMA =
  require 'scaled_markdown.mods.heading.config_schema'
local heading_render = require 'scaled_markdown.mods.heading.render'

---@type ModProps
local HEADING_MOD = {
  name = 'heading',
  language = LANGUAGE_ENUM.MARKDOWN,
  query = HEADING_QUERY,
  default_config = DEFAULT_HEADING_CONFIG,
  config_schema = HEADING_CONFIG_SCHEMA,
  highlights = heading_highlight.build_definitions,
  render = heading_render.render,
  release = art_store.release,
}

return HEADING_MOD
