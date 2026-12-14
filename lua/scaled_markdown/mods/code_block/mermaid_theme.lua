local color_math = require 'scaled_markdown.core.highlight.color_math'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'
local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local THEME = 'base'
local DARK_BACKGROUND = 'dark'
local DARK_FALLBACK_TEXT = '#ffffff'
local LIGHT_FALLBACK_TEXT = '#000000'
local PRIMARY_FILL_RATIO = 0.15
local SECONDARY_FILL_RATIO = 0.25
local TERTIARY_FILL_RATIO = 0.08
local BORDER_FALLBACK_RATIO = 0.6
local LINE_FALLBACK_RATIO = 0.5
---@type string[]
local NATURAL_SIZE_DIAGRAMS =
  { 'flowchart', 'sequence', 'state', 'class', 'er' }
---@type string[]
local TEXT_GROUPS = { 'Normal' }
---@type string[]
local BORDER_GROUPS = { 'Function', 'Special', 'Statement' }
---@type string[]
local LINE_GROUPS = { 'Comment', 'NonText' }

---@class mermaid_theme
local mermaid_theme = {}

---@param background string
---@param text string
---@param ratio number
---@return string
local function blend(background, text, ratio)
  return color_math.interpolate_hex({ background, text }, ratio)
end

---@return table<string, string|boolean>
function mermaid_theme.variables()
  local is_dark = vim.o.background == DARK_BACKGROUND
  local background = terminal_image_background.resolve()
  local text = theme_color_resolver.resolve_foreground(TEXT_GROUPS)
    or (is_dark and DARK_FALLBACK_TEXT or LIGHT_FALLBACK_TEXT)
  local border = theme_color_resolver.resolve_foreground(BORDER_GROUPS)
    or blend(background, text, BORDER_FALLBACK_RATIO)
  local line = theme_color_resolver.resolve_foreground(LINE_GROUPS)
    or blend(background, text, LINE_FALLBACK_RATIO)
  local secondary = blend(background, text, SECONDARY_FILL_RATIO)
  return {
    darkMode = is_dark,
    background = background,
    primaryColor = blend(background, text, PRIMARY_FILL_RATIO),
    secondaryColor = secondary,
    tertiaryColor = blend(background, text, TERTIARY_FILL_RATIO),
    primaryTextColor = text,
    secondaryTextColor = text,
    tertiaryTextColor = text,
    textColor = text,
    titleColor = text,
    noteTextColor = text,
    noteBkgColor = secondary,
    primaryBorderColor = border,
    secondaryBorderColor = border,
    tertiaryBorderColor = border,
    noteBorderColor = border,
    lineColor = line,
    arrowheadColor = line,
    edgeLabelBackground = background,
  }
end

---@return string
function mermaid_theme.encode()
  ---@type table<string, any>
  local config = { theme = THEME, themeVariables = mermaid_theme.variables() }
  for _, diagram in ipairs(NATURAL_SIZE_DIAGRAMS) do
    config[diagram] = { useMaxWidth = false }
  end
  return vim.json.encode(config, { sort_keys = true })
end

return mermaid_theme
