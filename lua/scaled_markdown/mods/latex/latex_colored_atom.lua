local LATEX_ATOM_KIND_ENUM =
  require 'scaled_markdown.mods.latex.enums.latex_atom_kind_enum'

local COLOR_OPENING_FORMAT = '\\textcolor{%s}{'
local GROUP_OPENING = '{'
local GROUP_CLOSING = '}'
local LIMITS_COMMAND = '\\limits'
local NO_LIMITS_COMMAND = '\\nolimits'

---@type table<LatexAtomKindEnum, string>
local CLASS_COMMAND_BY_KIND = {
  [LATEX_ATOM_KIND_ENUM.BINARY] = '\\mathbin',
  [LATEX_ATOM_KIND_ENUM.RELATION] = '\\mathrel',
  [LATEX_ATOM_KIND_ENUM.OPENING] = '\\mathopen',
  [LATEX_ATOM_KIND_ENUM.CLOSING] = '\\mathclose',
  [LATEX_ATOM_KIND_ENUM.OPERATOR] = '\\mathop',
}

---@class LatexColoredAtomProps
---@field kind LatexAtomKindEnum
---@field color string
---@field is_argument boolean
---@field limits? boolean

---@class latex_colored_atom
local latex_colored_atom = {}

---@param atom LatexColoredAtomProps
---@return string opening
---@return string closing
function latex_colored_atom.wrap(atom)
  local opening = COLOR_OPENING_FORMAT:format(atom.color)
  local closing = GROUP_CLOSING
  local class_command = CLASS_COMMAND_BY_KIND[atom.kind]
  if class_command then
    opening = class_command .. GROUP_OPENING .. opening
    closing = closing .. GROUP_CLOSING
  end
  if atom.limits ~= nil then
    closing = closing .. (atom.limits and LIMITS_COMMAND or NO_LIMITS_COMMAND)
  end
  if atom.is_argument then
    opening = GROUP_OPENING .. opening
    closing = closing .. GROUP_CLOSING
  end
  return opening, closing
end

---@param color string
---@return string opening
---@return string closing
function latex_colored_atom.wrap_script(color)
  return GROUP_OPENING .. COLOR_OPENING_FORMAT:format(color),
    GROUP_CLOSING .. GROUP_CLOSING
end

return latex_colored_atom
