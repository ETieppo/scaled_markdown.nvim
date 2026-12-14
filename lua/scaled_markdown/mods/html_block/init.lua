local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local HTML_CONFIG_SCHEMA =
  require 'scaled_markdown.core.html.html_config_schema'
local DEFAULT_HTML_BLOCK_CONFIG =
  require 'scaled_markdown.mods.html_block.default_config'
local HTML_BLOCK_QUERY = require 'scaled_markdown.mods.html_block.query'
local centered_text = require 'scaled_markdown.mods.html_block.centered_text'
local html_highlight = require 'scaled_markdown.core.html.html_highlight'
local html_block_render = require 'scaled_markdown.mods.html_block.render'

---@type ModProps
local HTML_BLOCK_MOD = {
  name = 'html_block',
  language = LANGUAGE_ENUM.MARKDOWN,
  query = HTML_BLOCK_QUERY,
  default_config = DEFAULT_HTML_BLOCK_CONFIG,
  config_schema = HTML_CONFIG_SCHEMA,
  highlights = html_highlight.DEFINITIONS,
  render = html_block_render.render,
  finish_render = centered_text.render,
}

return HTML_BLOCK_MOD
