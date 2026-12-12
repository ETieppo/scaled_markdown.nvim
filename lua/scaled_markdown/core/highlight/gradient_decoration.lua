local color_math = require 'scaled_markdown.core.highlight.color_math'
local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local gradient_position =
  require 'scaled_markdown.core.highlight.gradient_position'

---@alias GradientDecorationBuilderProps fun(fg?: string, bg?: string): vim.api.keyset.highlight

---@class gradient_decoration
local gradient_decoration = {}

---@param color_props? ColorProps
---@return boolean
function gradient_decoration.is_gradient(color_props)
  local props = color_props or {}
  local fg_colors = gradient_palette.normalize_colors(props.fg)
  local bg_colors = gradient_palette.normalize_colors(props.bg)
  return (fg_colors ~= nil and #fg_colors > 1)
    or (bg_colors ~= nil and #bg_colors > 1)
end

---@param base_group string
---@param color_props? ColorProps
---@param column integer
---@param width integer
---@return string
function gradient_decoration.group_at(base_group, color_props, column, width)
  if not gradient_decoration.is_gradient(color_props) then return base_group end
  return base_group
    .. gradient_position.step(
      gradient_position.ratio(column, width),
      gradient_palette.step_count()
    )
end

---@param colors? string[]
---@param ratio number
---@return string?
local function color_at(colors, ratio)
  return colors and color_math.interpolate_hex(colors, ratio) or nil
end

---@param definitions HighlightDefinitionsProps
---@param base_group string
---@param color_props? ColorProps
---@param build_definition GradientDecorationBuilderProps
function gradient_decoration.add_definitions(
  definitions,
  base_group,
  color_props,
  build_definition
)
  local props = color_props or {}
  local fg_colors = gradient_palette.normalize_colors(props.fg)
  local bg_colors = gradient_palette.normalize_colors(props.bg)
  if not fg_colors and not bg_colors then
    definitions[base_group] = build_definition()
    return
  end
  ---@param ratio number
  ---@return vim.api.keyset.highlight
  local function build_step_definition(ratio)
    return vim.tbl_extend(
      'force',
      build_definition(color_at(fg_colors, ratio), color_at(bg_colors, ratio)),
      { default = false }
    )
  end
  definitions[base_group] = build_step_definition(0)
  if not gradient_decoration.is_gradient(color_props) then return end
  local step_count = gradient_palette.step_count()
  for step = 1, step_count do
    definitions[base_group .. step] =
      build_step_definition(gradient_position.ratio(step - 1, step_count))
  end
end

return gradient_decoration
