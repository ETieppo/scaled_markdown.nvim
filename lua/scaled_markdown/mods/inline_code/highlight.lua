local CODE_SPAN_SOURCE_HIGHLIGHT = '@markup.raw.markdown_inline'

---@class InlineCodeHighlightGroupsProps
---@field CODE_SPAN string

---@class InlineCodeHighlightProps
---@field GROUPS InlineCodeHighlightGroupsProps
---@field build_definitions fun(): HighlightDefinitionsProps

---@type InlineCodeHighlightGroupsProps
local INLINE_CODE_HIGHLIGHT_GROUPS = {
  CODE_SPAN = 'ScaledMarkdownInlineCode',
}

---@return HighlightDefinitionsProps
local function build_definitions()
  local code_span_source =
    vim.api.nvim_get_hl(0, { name = CODE_SPAN_SOURCE_HIGHLIGHT, link = false }) --[[@as vim.api.keyset.highlight]]
  return {
    [INLINE_CODE_HIGHLIGHT_GROUPS.CODE_SPAN] = vim.tbl_extend(
      'force',
      code_span_source,
      { nocombine = true }
    ),
  }
end

---@type InlineCodeHighlightProps
local INLINE_CODE_HIGHLIGHT = {
  GROUPS = INLINE_CODE_HIGHLIGHT_GROUPS,
  build_definitions = build_definitions,
}

return INLINE_CODE_HIGHLIGHT
