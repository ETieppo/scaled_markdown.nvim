local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local TEXT_CAPTURE_ENUM = require 'scaled_markdown.mods.text.enums.capture_enum'

---@class TextHighlightGroupsProps
---@field EMPHASIS string
---@field STRONG_EMPHASIS string
---@field STRIKETHROUGH string

---@class TextHighlightProps
---@field GROUPS TextHighlightGroupsProps
---@field DEFINITIONS HighlightDefinitionsProps
---@field capture_group fun(capture_name: string, mod_config: TextConfigProps): string?

---@type TextHighlightGroupsProps
local TEXT_HIGHLIGHT_GROUPS = {
  EMPHASIS = 'ScaledMarkdownTextEmphasis',
  STRONG_EMPHASIS = 'ScaledMarkdownTextStrongEmphasis',
  STRIKETHROUGH = 'ScaledMarkdownTextStrikethrough',
}

---@type table<string, string>
local HIGHLIGHT_GROUP_BY_CAPTURE = {
  [TEXT_CAPTURE_ENUM.EMPHASIS] = TEXT_HIGHLIGHT_GROUPS.EMPHASIS,
  [TEXT_CAPTURE_ENUM.STRONG_EMPHASIS] = TEXT_HIGHLIGHT_GROUPS.STRONG_EMPHASIS,
  [TEXT_CAPTURE_ENUM.STRIKETHROUGH] = TEXT_HIGHLIGHT_GROUPS.STRIKETHROUGH,
}

---@type TextHighlightProps
local TEXT_HIGHLIGHT = {
  GROUPS = TEXT_HIGHLIGHT_GROUPS,
  DEFINITIONS = {
    [TEXT_HIGHLIGHT_GROUPS.EMPHASIS] = { italic = true },
    [TEXT_HIGHLIGHT_GROUPS.STRONG_EMPHASIS] = { bold = true },
    [TEXT_HIGHLIGHT_GROUPS.STRIKETHROUGH] = { strikethrough = true },
  },
  capture_group = function(capture_name, mod_config)
    local group = HIGHLIGHT_GROUP_BY_CAPTURE[capture_name]
    return group and highlight_override.group(group, mod_config)
  end,
}

return TEXT_HIGHLIGHT
