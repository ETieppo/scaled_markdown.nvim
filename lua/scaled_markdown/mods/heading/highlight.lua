local theme_color_resolver =
  require 'scaled_markdown.core.highlight.theme_color_resolver'

local MUTED_SOURCE_HIGHLIGHT = 'Comment'
---@type string[]
local LINK_SOURCE_HIGHLIGHTS = {
  '@markup.link.label.markdown_inline',
  '@markup.link.label',
  '@markup.link',
  'Identifier',
}

---@class HeadingHighlightGroupsProps
---@field MUTED string
---@field LINK string

---@type HeadingHighlightGroupsProps
local HEADING_HIGHLIGHT_GROUPS = {
  MUTED = 'ScaledMarkdownHeadingMuted',
  LINK = 'ScaledMarkdownHeadingLink',
}

---@class HeadingHighlightProps
---@field GROUPS HeadingHighlightGroupsProps
---@field build_definitions fun(): HighlightDefinitionsProps
---@field link_color fun(): string?
local HEADING_HIGHLIGHT = {
  GROUPS = HEADING_HIGHLIGHT_GROUPS,
}

---@return HighlightDefinitionsProps
function HEADING_HIGHLIGHT.build_definitions()
  local muted_source =
    vim.api.nvim_get_hl(0, { name = MUTED_SOURCE_HIGHLIGHT, link = false })
  return {
    [HEADING_HIGHLIGHT_GROUPS.MUTED] = { fg = muted_source.fg, italic = true },
    [HEADING_HIGHLIGHT_GROUPS.LINK] = {
      fg = theme_color_resolver.resolve_foreground(LINK_SOURCE_HIGHLIGHTS),
      bold = true,
    },
  }
end

---@return string?
function HEADING_HIGHLIGHT.link_color()
  return theme_color_resolver.resolve_foreground {
    HEADING_HIGHLIGHT_GROUPS.LINK,
  }
end

return HEADING_HIGHLIGHT
