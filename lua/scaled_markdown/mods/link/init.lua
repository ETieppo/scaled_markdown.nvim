local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local LINK_CONFIG_SCHEMA = require 'scaled_markdown.mods.link.config_schema'
local DEFAULT_LINK_CONFIG = require 'scaled_markdown.mods.link.default_config'
local LINK_QUERY = require 'scaled_markdown.mods.link.query'
local link_highlight = require 'scaled_markdown.mods.link.highlight'
local link_inline_styles = require 'scaled_markdown.mods.link.inline_styles'
local link_render = require 'scaled_markdown.mods.link.render'

---@type ModProps
local LINK_MOD = {
  name = 'link',
  language = LANGUAGE_ENUM.MARKDOWN_INLINE,
  query = LINK_QUERY,
  config_schema = LINK_CONFIG_SCHEMA,
  default_config = DEFAULT_LINK_CONFIG,
  highlights = link_highlight.DEFINITIONS,
  render = link_render.render,
  read_inline_styles = link_inline_styles.read,
}

return LINK_MOD
