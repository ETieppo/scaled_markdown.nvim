local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'
local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local FALLBACK_BACKGROUND_COLOR = '#000000'

---@class terminal_image_background
local terminal_image_background = {}

---@return string
function terminal_image_background.resolve()
  return theme_color_resolver.resolve_background(
    CORE_CONSTANTS.PADDING_HIGHLIGHT
  ) or terminal_query.identity().background_color or FALLBACK_BACKGROUND_COLOR
end

return terminal_image_background
