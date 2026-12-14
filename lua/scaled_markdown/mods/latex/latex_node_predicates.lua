local LATEX_NODE_KIND_ENUM =
  require 'scaled_markdown.mods.latex.enums.latex_node_kind_enum'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class latex_node_predicates
local latex_node_predicates = {}

---@param node LatexNodeProps?
---@return boolean
function latex_node_predicates.is_blank_text(node)
  return node ~= nil
    and node.kind == LATEX_NODE_KIND_ENUM.TEXT
    and utf8_text.is_blank(node.text)
end

return latex_node_predicates
