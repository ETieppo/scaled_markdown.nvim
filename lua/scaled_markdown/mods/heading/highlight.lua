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

---@class HeadingHighlightProps
---@field GROUPS HeadingHighlightGroupsProps
---@field build_definitions fun(): HighlightDefinitionsProps
---@field link_color fun(): string?

---@type HeadingHighlightGroupsProps
local HEADING_HIGHLIGHT_GROUPS = {
  MUTED = 'ScaledMarkdownHeadingMuted',
  LINK = 'ScaledMarkdownHeadingLink',
}

---@return HighlightDefinitionsProps
local function build_definitions()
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
local function link_color()
  return theme_color_resolver.resolve_foreground {
    HEADING_HIGHLIGHT_GROUPS.LINK,
  }
end

---@type HeadingHighlightProps
local HEADING_HIGHLIGHT = {
  GROUPS = HEADING_HIGHLIGHT_GROUPS,
  build_definitions = build_definitions,
  link_color = link_color,
}

return HEADING_HIGHLIGHT
