local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local latex_highlight = require 'scaled_markdown.mods.latex.highlight'
local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local FALLBACK_GROUP = 'Normal'
local LIGHT_BACKGROUND = 'light'
local DARK_TEXT_COLOR = '#000000'
local LIGHT_TEXT_COLOR = '#ffffff'

---@class latex_picture_colors
local latex_picture_colors = {}

---@param mod_config LatexConfigProps
---@return LatexPictureColorsProps
function latex_picture_colors.resolve(mod_config)
  local math_group =
    highlight_override.group(latex_highlight.GROUPS.MATH, mod_config)
  local base = theme_color_resolver.resolve_foreground {
    math_group,
    FALLBACK_GROUP,
  } or (vim.o.background == LIGHT_BACKGROUND and DARK_TEXT_COLOR or LIGHT_TEXT_COLOR)
  ---@type LatexPictureColorsProps
  local colors = { base = base, by_class = {} }
  if not mod_config.highlight_symbols then return colors end
  for symbol_class, group in pairs(latex_highlight.GROUPS.BY_SYMBOL_CLASS) do
    local color = theme_color_resolver.resolve_foreground {
      highlight_override.group(group, mod_config),
      math_group,
      FALLBACK_GROUP,
    }
    if color and color ~= base then colors.by_class[symbol_class] = color end
  end
  return colors
end

return latex_picture_colors
