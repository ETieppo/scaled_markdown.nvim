local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local DEFAULT_LATEX_CONFIG = require 'scaled_markdown.mods.latex.default_config'
local LATEX_QUERY = require 'scaled_markdown.mods.latex.query'
local latex_fenced_block =
  require 'scaled_markdown.mods.latex.latex_fenced_block'
local latex_health = require 'scaled_markdown.mods.latex.latex_health'
local latex_highlight = require 'scaled_markdown.mods.latex.highlight'
local latex_inline_spans =
  require 'scaled_markdown.mods.latex.latex_inline_spans'
local latex_render = require 'scaled_markdown.mods.latex.render'

---@type ModProps
local LATEX_MOD = {
  name = 'latex',
  language = LANGUAGE_ENUM.MARKDOWN_INLINE,
  query = LATEX_QUERY,
  default_config = DEFAULT_LATEX_CONFIG,
  highlights = latex_highlight.DEFINITIONS,
  render = latex_render.render,
  read_inline_spans = latex_inline_spans.read,
  render_fenced_block = latex_fenced_block.render,
  check_health = latex_health.check,
}

return LATEX_MOD
