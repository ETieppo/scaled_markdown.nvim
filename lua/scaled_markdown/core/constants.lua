local NORMAL_HIGHLIGHT = 'Normal'

---@class CoreConstantsProps
---@field PLUGIN_NAME string
---@field NAMESPACE_NAME string
---@field IMAGE_REDRAW_NAMESPACE_NAME string
---@field AUGROUP_NAME string
---@field BUFFER_AUGROUP_PREFIX string
---@field COMMAND_NAME string
---@field GRADIENT_HIGHLIGHT_PREFIX string
---@field NORMAL_HIGHLIGHT string
---@field PADDING_HIGHLIGHT string
---@field RENDER_DEBOUNCE_MS integer
---@field VIEWPORT_MARGIN_LINES integer
---@field TEXT_ART_TIMEOUT_MS integer
---@field UNBOUNDED_TEXT_ART_WIDTH integer
---@field AUTOLINK_DELIMITER_WIDTH integer
---@field MILLISECONDS_PER_SECOND integer

---@type CoreConstantsProps
local CORE_CONSTANTS = {
  PLUGIN_NAME = 'scaled_markdown',
  NAMESPACE_NAME = 'scaled_markdown',
  IMAGE_REDRAW_NAMESPACE_NAME = 'scaled_markdown_image_redraw',
  AUGROUP_NAME = 'ScaledMarkdown',
  BUFFER_AUGROUP_PREFIX = 'ScaledMarkdownBuffer',
  COMMAND_NAME = 'ScaledMarkdown',
  GRADIENT_HIGHLIGHT_PREFIX = 'ScaledMarkdownGradient',
  NORMAL_HIGHLIGHT = NORMAL_HIGHLIGHT,
  PADDING_HIGHLIGHT = NORMAL_HIGHLIGHT,
  RENDER_DEBOUNCE_MS = 25,
  VIEWPORT_MARGIN_LINES = 40,
  TEXT_ART_TIMEOUT_MS = 3000,
  UNBOUNDED_TEXT_ART_WIDTH = 4000,
  AUTOLINK_DELIMITER_WIDTH = 1,
  MILLISECONDS_PER_SECOND = 1000,
}

return CORE_CONSTANTS
