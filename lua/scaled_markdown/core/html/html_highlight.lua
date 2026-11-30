---@class HtmlHighlightGroupsProps
---@field BOLD string
---@field ITALIC string
---@field UNDERLINE string
---@field STRIKETHROUGH string
---@field MARK string
---@field KEYBOARD string
---@field CODE string
---@field SCRIPT string
---@field SMALL string
---@field LINK string
---@field ICON string
---@field COMMENT string

---@class HtmlHighlightProps
---@field GROUPS HtmlHighlightGroupsProps
---@field DEFINITIONS HighlightDefinitionsProps

---@type HtmlHighlightGroupsProps
local HTML_HIGHLIGHT_GROUPS = {
  BOLD = 'ScaledMarkdownHtmlBold',
  ITALIC = 'ScaledMarkdownHtmlItalic',
  UNDERLINE = 'ScaledMarkdownHtmlUnderline',
  STRIKETHROUGH = 'ScaledMarkdownHtmlStrikethrough',
  MARK = 'ScaledMarkdownHtmlMark',
  KEYBOARD = 'ScaledMarkdownHtmlKeyboard',
  CODE = 'ScaledMarkdownHtmlCode',
  SCRIPT = 'ScaledMarkdownHtmlScript',
  SMALL = 'ScaledMarkdownHtmlSmall',
  LINK = 'ScaledMarkdownHtmlLink',
  ICON = 'ScaledMarkdownHtmlIcon',
  COMMENT = 'ScaledMarkdownHtmlComment',
}

---@type HtmlHighlightProps
local HTML_HIGHLIGHT = {
  GROUPS = HTML_HIGHLIGHT_GROUPS,
  DEFINITIONS = {
    [HTML_HIGHLIGHT_GROUPS.BOLD] = { bold = true },
    [HTML_HIGHLIGHT_GROUPS.ITALIC] = { italic = true },
    [HTML_HIGHLIGHT_GROUPS.UNDERLINE] = { underline = true },
    [HTML_HIGHLIGHT_GROUPS.STRIKETHROUGH] = { strikethrough = true },
    [HTML_HIGHLIGHT_GROUPS.MARK] = { link = 'Search' },
    [HTML_HIGHLIGHT_GROUPS.KEYBOARD] = { link = 'PmenuSel' },
    [HTML_HIGHLIGHT_GROUPS.CODE] = { link = '@markup.raw.markdown_inline' },
    [HTML_HIGHLIGHT_GROUPS.SCRIPT] = { link = 'Special' },
    [HTML_HIGHLIGHT_GROUPS.SMALL] = { link = 'Comment' },
    [HTML_HIGHLIGHT_GROUPS.LINK] = {
      link = '@markup.link.label.markdown_inline',
    },
    [HTML_HIGHLIGHT_GROUPS.ICON] = { link = '@markup.link.markdown_inline' },
    [HTML_HIGHLIGHT_GROUPS.COMMENT] = { link = 'Comment' },
  },
}

return HTML_HIGHLIGHT
