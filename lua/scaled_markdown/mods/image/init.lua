local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local DEFAULT_IMAGE_CONFIG = require 'scaled_markdown.mods.image.default_config'
local IMAGE_QUERY = require 'scaled_markdown.mods.image.query'
local image_highlight = require 'scaled_markdown.mods.image.highlight'
local image_inline_spans = require 'scaled_markdown.mods.image.inline_spans'
local image_render = require 'scaled_markdown.mods.image.render'

---@type ModProps
local IMAGE_MOD = {
  name = 'image',
  language = LANGUAGE_ENUM.MARKDOWN_INLINE,
  query = IMAGE_QUERY,
  default_config = DEFAULT_IMAGE_CONFIG,
  highlights = image_highlight.DEFINITIONS,
  render = image_render.render,
  read_inline_spans = image_inline_spans.read,
}

return IMAGE_MOD
