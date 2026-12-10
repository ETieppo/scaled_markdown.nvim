local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local color_math = require 'scaled_markdown.core.highlight.color_math'
local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local gradient_position =
  require 'scaled_markdown.core.highlight.gradient_position'
local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local UNDERLINE_BLEND_RATIO = 0.3
local STRIPE_BLEND_RATIO = 0.06
---@type string[]
local UNDERLINE_FALLBACK_SOURCES = { 'Comment' }
local STRIPE_FALLBACK_GROUP = 'CursorLine'

---@class TableHighlightGroupsProps
---@field HEADER_CELL string
---@field BODY_CELL string
---@field INLINE_CODE string
---@field ROW_UNDERLINE string
---@field ROW_STRIPE string

---@class TableHighlightProps
---@field GROUPS TableHighlightGroupsProps
---@field build_definitions fun(mod_config: TableConfigProps): HighlightDefinitionsProps
---@field group_at fun(base_group: string, decoration_props?: TableRowDecorationProps, column: integer, width: integer): string

---@type TableHighlightGroupsProps
local TABLE_HIGHLIGHT_GROUPS = {
  HEADER_CELL = 'ScaledMarkdownTableHeaderCell',
  BODY_CELL = 'ScaledMarkdownTableBodyCell',
  INLINE_CODE = 'ScaledMarkdownTableInlineCode',
  ROW_UNDERLINE = 'ScaledMarkdownTableRowUnderline',
  ROW_STRIPE = 'ScaledMarkdownTableRowStripe',
}

---@param ratio number
---@return string?
local function blend_theme_colors(ratio)
  local background =
    theme_color_resolver.resolve_background(CORE_CONSTANTS.NORMAL_HIGHLIGHT)
  local foreground = theme_color_resolver.resolve_foreground {
    CORE_CONSTANTS.NORMAL_HIGHLIGHT,
  }
  if not background or not foreground then return nil end
  return color_math.interpolate_hex({ background, foreground }, ratio)
end

---@param decoration_props? TableRowDecorationProps
---@return boolean
local function is_gradient(decoration_props)
  local props = decoration_props or {}
  local fg_colors = gradient_palette.normalize_colors(props.fg)
  local bg_colors = gradient_palette.normalize_colors(props.bg)
  return (fg_colors ~= nil and #fg_colors > 1)
    or (bg_colors ~= nil and #bg_colors > 1)
end

---@param base_group string
---@param decoration_props? TableRowDecorationProps
---@param column integer
---@param width integer
---@return string
local function group_at(base_group, decoration_props, column, width)
  if not is_gradient(decoration_props) then return base_group end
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

---@alias TableDecorationBuilderProps fun(fg?: string, bg?: string): vim.api.keyset.highlight

---@param definitions HighlightDefinitionsProps
---@param base_group string
---@param decoration_props? TableRowDecorationProps
---@param build_definition TableDecorationBuilderProps
local function add_decoration_definitions(
  definitions,
  base_group,
  decoration_props,
  build_definition
)
  local props = decoration_props or {}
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
  if not is_gradient(decoration_props) then return end
  local step_count = gradient_palette.step_count()
  for step = 1, step_count do
    definitions[base_group .. step] =
      build_step_definition(gradient_position.ratio(step - 1, step_count))
  end
end

---@param fg? string
---@param bg? string
---@return vim.api.keyset.highlight
local function build_underline_definition(fg, bg)
  return {
    underline = true,
    sp = fg
      or blend_theme_colors(UNDERLINE_BLEND_RATIO)
      or theme_color_resolver.resolve_foreground(UNDERLINE_FALLBACK_SOURCES),
    bg = bg,
  }
end

---@param fg? string
---@param bg? string
---@return vim.api.keyset.highlight
local function build_stripe_definition(fg, bg)
  local background = bg or blend_theme_colors(STRIPE_BLEND_RATIO)
  if not background and not fg then return { link = STRIPE_FALLBACK_GROUP } end
  return { fg = fg, bg = background }
end

---@param mod_config TableConfigProps
---@return HighlightDefinitionsProps
local function build_definitions(mod_config)
  ---@type HighlightDefinitionsProps
  local definitions = {
    [TABLE_HIGHLIGHT_GROUPS.HEADER_CELL] = { link = '@markup.heading.markdown' },
    [TABLE_HIGHLIGHT_GROUPS.BODY_CELL] = {
      link = CORE_CONSTANTS.NORMAL_HIGHLIGHT,
    },
    [TABLE_HIGHLIGHT_GROUPS.INLINE_CODE] = {
      link = '@markup.raw.markdown_inline',
    },
  }
  add_decoration_definitions(
    definitions,
    TABLE_HIGHLIGHT_GROUPS.ROW_UNDERLINE,
    mod_config.row_underline,
    build_underline_definition
  )
  add_decoration_definitions(
    definitions,
    TABLE_HIGHLIGHT_GROUPS.ROW_STRIPE,
    mod_config.row_stripes,
    build_stripe_definition
  )
  return definitions
end

---@type TableHighlightProps
local TABLE_HIGHLIGHT = {
  GROUPS = TABLE_HIGHLIGHT_GROUPS,
  build_definitions = build_definitions,
  group_at = group_at,
}

return TABLE_HIGHLIGHT
