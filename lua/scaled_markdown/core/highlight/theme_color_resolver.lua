local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local color_math = require 'scaled_markdown.core.highlight.color_math'

---@class theme_color_resolver
local theme_color_resolver = {}

---@param group_names string[]
---@return string?
function theme_color_resolver.resolve_foreground(group_names)
  for _, group_name in ipairs(group_names) do
    local highlight =
      vim.api.nvim_get_hl(0, { name = group_name, link = false })
    if highlight.fg then return color_math.integer_to_hex(highlight.fg) end
  end
  return nil
end

---@param group_name string
---@return string?
function theme_color_resolver.resolve_background(group_name)
  local highlight = vim.api.nvim_get_hl(0, { name = group_name, link = false })
  return highlight.bg and color_math.integer_to_hex(highlight.bg) or nil
end

---@param ratio number
---@return string?
function theme_color_resolver.blend_normal(ratio)
  local background =
    theme_color_resolver.resolve_background(CORE_CONSTANTS.NORMAL_HIGHLIGHT)
  local foreground = theme_color_resolver.resolve_foreground {
    CORE_CONSTANTS.NORMAL_HIGHLIGHT,
  }
  if not background or not foreground then return nil end
  return color_math.interpolate_hex({ background, foreground }, ratio)
end

return theme_color_resolver
