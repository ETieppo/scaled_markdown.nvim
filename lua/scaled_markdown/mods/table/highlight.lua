local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local color_math = require 'scaled_markdown.core.highlight.color_math'
local config_store = require 'scaled_markdown.core.config.config_store'
local gradient_palette =
  require 'scaled_markdown.core.highlight.gradient_palette'
local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local MOD_NAME = 'table'
local UNDERLINE_BLEND_RATIO = 0.3
local STRIPE_BLEND_RATIO = 0.06
---@type string[]
local UNDERLINE_FALLBACK_SOURCES = { 'Comment' }
local STRIPE_FALLBACK_GROUP = 'CursorLine'
local GRADIENT_STEPS = 16

---@class TableHighlightGroupsProps
---@field HEADER_CELL string
---@field BODY_CELL string
---@field INLINE_CODE string
---@field ROW_UNDERLINE string
---@field ROW_STRIPE string

---@class TableHighlightProps
---@field GROUPS TableHighlightGroupsProps
---@field build_definitions fun(): HighlightDefinitionsProps
---@field is_gradient fun(decoration_props?: TableRowDecorationProps): boolean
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
    theme_color_resolver.resolve_background(CORE_CONSTANTS.PADDING_HIGHLIGHT)
  local foreground = theme_color_resolver.resolve_foreground {
    CORE_CONSTANTS.PADDING_HIGHLIGHT,
  }
  if not background or not foreground then return nil end
  return color_math.interpolate_hex({ background, foreground }, ratio)
end

---@return TableConfigProps
local function resolve_mod_config()
  local config = config_store.get()
  return (config and config.mods[MOD_NAME] or {}) --[[@as TableConfigProps]]
end

---@param decoration_props? TableRowDecorationProps
---@return string[]?
local function resolve_configured_colors(decoration_props)
  local colors = (decoration_props or {}).colors
  return colors and gradient_palette.colors(colors) or nil
end

---@param decoration_props? TableRowDecorationProps
---@return boolean
local function is_gradient(decoration_props)
  local colors = resolve_configured_colors(decoration_props)
  return colors ~= nil and #colors > 1
end

---@param base_group string
---@param decoration_props? TableRowDecorationProps
---@param column integer
---@param width integer
---@return string
local function group_at(base_group, decoration_props, column, width)
  if not is_gradient(decoration_props) then return base_group end
  local ratio = width > 1 and column / (width - 1) or 0
  return base_group .. (math.floor(ratio * (GRADIENT_STEPS - 1) + 0.5) + 1)
end

---@param definitions HighlightDefinitionsProps
---@param base_group string
---@param decoration_props? TableRowDecorationProps
---@param theme_definition vim.api.keyset.highlight
---@param build_definition fun(color: string): vim.api.keyset.highlight
local function add_decoration_definitions(
  definitions,
  base_group,
  decoration_props,
  theme_definition,
  build_definition
)
  local colors = resolve_configured_colors(decoration_props)
  if not colors then
    definitions[base_group] = theme_definition
    return
  end
  ---@param color string
  ---@return vim.api.keyset.highlight
  local function build_explicit_definition(color)
    return vim.tbl_extend('force', build_definition(color), { default = false })
  end
  definitions[base_group] = build_explicit_definition(colors[1])
  if #colors == 1 then return end
  for step = 1, GRADIENT_STEPS do
    definitions[base_group .. step] = build_explicit_definition(
      color_math.interpolate_hex(colors, (step - 1) / (GRADIENT_STEPS - 1))
    )
  end
end

---@param color? string
---@return vim.api.keyset.highlight
local function build_underline_definition(color)
  return { underline = true, sp = color }
end

---@param color string
---@return vim.api.keyset.highlight
local function build_stripe_definition(color) return { bg = color } end

---@return vim.api.keyset.highlight
local function build_theme_underline_definition()
  return build_underline_definition(
    blend_theme_colors(UNDERLINE_BLEND_RATIO)
      or theme_color_resolver.resolve_foreground(UNDERLINE_FALLBACK_SOURCES)
  )
end

---@return vim.api.keyset.highlight
local function build_theme_stripe_definition()
  local theme_color = blend_theme_colors(STRIPE_BLEND_RATIO)
  if not theme_color then return { link = STRIPE_FALLBACK_GROUP } end
  return build_stripe_definition(theme_color)
end

---@return HighlightDefinitionsProps
local function build_definitions()
  local mod_config = resolve_mod_config()
  ---@type HighlightDefinitionsProps
  local definitions = {
    [TABLE_HIGHLIGHT_GROUPS.HEADER_CELL] = { link = '@markup.heading.markdown' },
    [TABLE_HIGHLIGHT_GROUPS.BODY_CELL] = { link = 'Normal' },
    [TABLE_HIGHLIGHT_GROUPS.INLINE_CODE] = {
      link = '@markup.raw.markdown_inline',
    },
  }
  add_decoration_definitions(
    definitions,
    TABLE_HIGHLIGHT_GROUPS.ROW_UNDERLINE,
    mod_config.row_underline,
    build_theme_underline_definition(),
    build_underline_definition
  )
  add_decoration_definitions(
    definitions,
    TABLE_HIGHLIGHT_GROUPS.ROW_STRIPE,
    mod_config.row_stripes,
    build_theme_stripe_definition(),
    build_stripe_definition
  )
  return definitions
end

---@type TableHighlightProps
local TABLE_HIGHLIGHT = {
  GROUPS = TABLE_HIGHLIGHT_GROUPS,
  build_definitions = build_definitions,
  is_gradient = is_gradient,
  group_at = group_at,
}

return TABLE_HIGHLIGHT
