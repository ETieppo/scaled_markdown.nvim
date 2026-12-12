---@alias LinkTargetKindEnum 'anchor'|'external'|'file'

---@class LinkTargetKindEnumProps
---@field ANCHOR LinkTargetKindEnum
---@field EXTERNAL LinkTargetKindEnum
---@field FILE LinkTargetKindEnum

---@type LinkTargetKindEnumProps
local LINK_TARGET_KIND_ENUM = {
  ANCHOR = 'anchor',
  EXTERNAL = 'external',
  FILE = 'file',
}

return LINK_TARGET_KIND_ENUM
