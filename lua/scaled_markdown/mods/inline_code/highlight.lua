local gradient_decoration =
  require 'scaled_markdown.core.highlight.gradient_decoration'
local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local CODE_SPAN_SOURCE_HIGHLIGHT = '@markup.raw.markdown_inline'
local DEFAULT_BACKGROUND_BLEND_RATIO = 0.15

---@class InlineCodeHighlightGroupsProps
---@field CODE_SPAN string

---@class InlineCodeHighlightProps
---@field GROUPS InlineCodeHighlightGroupsProps
---@field build_definitions fun(mod_config: InlineCodeConfigProps): HighlightDefinitionsProps

---@type InlineCodeHighlightGroupsProps
local INLINE_CODE_HIGHLIGHT_GROUPS = {
  CODE_SPAN = 'ScaledMarkdownInlineCode',
}

---@param mod_config InlineCodeConfigProps
---@return HighlightDefinitionsProps
local function build_definitions(mod_config)
  local code_span_source =
    vim.api.nvim_get_hl(0, { name = CODE_SPAN_SOURCE_HIGHLIGHT, link = false }) --[[@as vim.api.keyset.highlight]]
  ---@type HighlightDefinitionsProps
  local definitions = {}
  gradient_decoration.add_definitions(
    definitions,
    INLINE_CODE_HIGHLIGHT_GROUPS.CODE_SPAN,
    mod_config,
    function(fg, bg)
      return vim.tbl_extend('force', code_span_source, {
        fg = fg or code_span_source.fg,
        bg = bg or code_span_source.bg or theme_color_resolver.blend_normal(
          DEFAULT_BACKGROUND_BLEND_RATIO
        ),
        nocombine = true,
      })
    end
  )
  return definitions
end

---@type InlineCodeHighlightProps
local INLINE_CODE_HIGHLIGHT = {
  GROUPS = INLINE_CODE_HIGHLIGHT_GROUPS,
  build_definitions = build_definitions,
}

return INLINE_CODE_HIGHLIGHT
