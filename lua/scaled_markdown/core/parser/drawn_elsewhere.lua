local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local node_ancestors = require 'scaled_markdown.core.parser.node_ancestors'

---@type table<string, boolean>
local DRAWN_ELSEWHERE_NODE_TYPES = {
  atx_heading = true,
  setext_heading = true,
  pipe_table = true,
}

---@class drawn_elsewhere
local drawn_elsewhere = {}

---@param buf integer
---@param row integer
---@param col integer
---@return boolean
function drawn_elsewhere.is_at(buf, row, col)
  local node = vim.treesitter.get_node {
    bufnr = buf,
    pos = { row, col },
    lang = LANGUAGE_ENUM.MARKDOWN,
    ignore_injections = true,
  }
  return node_ancestors.has_any_of_types(node, DRAWN_ELSEWHERE_NODE_TYPES)
end

return drawn_elsewhere
