---@alias HtmlTagKindEnum 'closing'|'comment'|'opening'|'other'|'self_closing'

---@class HtmlTagKindEnumProps
---@field OPENING HtmlTagKindEnum
---@field CLOSING HtmlTagKindEnum
---@field SELF_CLOSING HtmlTagKindEnum
---@field COMMENT HtmlTagKindEnum
---@field OTHER HtmlTagKindEnum

---@type HtmlTagKindEnumProps
local HTML_TAG_KIND_ENUM = {
  OPENING = 'opening',
  CLOSING = 'closing',
  SELF_CLOSING = 'self_closing',
  COMMENT = 'comment',
  OTHER = 'other',
}

return HTML_TAG_KIND_ENUM
