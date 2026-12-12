local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local gradient_decoration =
  require 'scaled_markdown.core.highlight.gradient_decoration'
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

---@param fg? string
---@param bg? string
---@return vim.api.keyset.highlight
local function build_underline_definition(fg, bg)
  return {
    underline = true,
    sp = fg
      or theme_color_resolver.blend_normal(UNDERLINE_BLEND_RATIO)
      or theme_color_resolver.resolve_foreground(UNDERLINE_FALLBACK_SOURCES),
    bg = bg,
  }
end

---@param fg? string
---@param bg? string
---@return vim.api.keyset.highlight
local function build_stripe_definition(fg, bg)
  local background = bg or theme_color_resolver.blend_normal(STRIPE_BLEND_RATIO)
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
  gradient_decoration.add_definitions(
    definitions,
    TABLE_HIGHLIGHT_GROUPS.ROW_UNDERLINE,
    mod_config.row_underline,
    build_underline_definition
  )
  gradient_decoration.add_definitions(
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
  group_at = gradient_decoration.group_at,
}

return TABLE_HIGHLIGHT
