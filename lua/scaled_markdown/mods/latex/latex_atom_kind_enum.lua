---@alias LatexAtomKindEnum
---| 'ordinary'
---| 'binary'
---| 'relation'
---| 'opening'
---| 'closing'
---| 'operator'

---@class LatexAtomKindEnumProps
---@field ORDINARY LatexAtomKindEnum
---@field BINARY LatexAtomKindEnum
---@field RELATION LatexAtomKindEnum
---@field OPENING LatexAtomKindEnum
---@field CLOSING LatexAtomKindEnum
---@field OPERATOR LatexAtomKindEnum

---@type LatexAtomKindEnumProps
local LATEX_ATOM_KIND_ENUM = {
  ORDINARY = 'ordinary',
  BINARY = 'binary',
  RELATION = 'relation',
  OPENING = 'opening',
  CLOSING = 'closing',
  OPERATOR = 'operator',
}

return LATEX_ATOM_KIND_ENUM
