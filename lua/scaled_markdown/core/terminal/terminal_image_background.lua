local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local TERM_PROGRAM_ENUM = require 'scaled_markdown.core.enums.term_program_enum'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'
local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local FALLBACK_BACKGROUND_COLOR = '#000000'
---@type table<string, boolean>
local CELL_CLEARING_TERMINAL_NAMES = { iterm2 = true }
---@type table<string, boolean>
local CELL_CLEARING_TERM_PROGRAMS = { [TERM_PROGRAM_ENUM.ITERM2] = true }

---@class terminal_image_background
local terminal_image_background = {}

---@param identity TerminalIdentityProps
---@return boolean
local function clears_cells_under_images(identity)
  return CELL_CLEARING_TERMINAL_NAMES[identity.name or ''] == true
    or CELL_CLEARING_TERM_PROGRAMS[vim.env.TERM_PROGRAM or ''] == true
end

---@return string
function terminal_image_background.resolve()
  local identity = terminal_query.identity()
  local theme_background =
    theme_color_resolver.resolve_background(CORE_CONSTANTS.PADDING_HIGHLIGHT)
  if clears_cells_under_images(identity) then
    return identity.background_color
      or theme_background
      or FALLBACK_BACKGROUND_COLOR
  end
  return theme_background
    or identity.background_color
    or FALLBACK_BACKGROUND_COLOR
end

return terminal_image_background
