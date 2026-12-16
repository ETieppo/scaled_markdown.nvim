local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local HTML_CONFIG_SCHEMA =
  require 'scaled_markdown.core.html.html_config_schema'
local DEFAULT_HTML_TAG_CONFIG =
  require 'scaled_markdown.mods.html_tag.default_config'
local HTML_TAG_QUERY = require 'scaled_markdown.mods.html_tag.query'
local html_highlight = require 'scaled_markdown.core.html.html_highlight'
local html_tag_inline_spans =
  require 'scaled_markdown.mods.html_tag.inline_spans'
local html_tag_render = require 'scaled_markdown.mods.html_tag.render'

---@type ModProps
local HTML_TAG_MOD = {
  name = 'html_tag',
  language = LANGUAGE_ENUM.MARKDOWN_INLINE,
  query = HTML_TAG_QUERY,
  default_config = DEFAULT_HTML_TAG_CONFIG,
  config_schema = HTML_CONFIG_SCHEMA,
  highlights = html_highlight.DEFINITIONS,
  render = html_tag_render.render,
  read_inline_spans = html_tag_inline_spans.read,
}

return HTML_TAG_MOD
