---@class node_children
local node_children = {}

---@param node TSNode
---@param predicate fun(child: TSNode): boolean
---@return TSNode?
function node_children.find(node, predicate)
  for child in node:iter_children() do
    if predicate(child) then return child end
  end
  return nil
end

---@param node TSNode
---@param child_type string
---@return TSNode?
function node_children.find_by_type(node, child_type)
  return node_children.find(
    node,
    ---@param child TSNode
    ---@return boolean
    function(child) return child:type() == child_type end
  )
end

---@param node TSNode
---@param child_type string
---@param source integer|string
---@return string?
function node_children.read_text_by_type(node, child_type, source)
  local child = node_children.find_by_type(node, child_type)
  return child and vim.treesitter.get_node_text(child, source) or nil
end

---@param node TSNode
---@param child_type string
---@return TSNode[]
function node_children.filter_by_type(node, child_type)
  ---@type TSNode[]
  local children = {}
  for child in node:iter_children() do
    if child:type() == child_type then children[#children + 1] = child end
  end
  return children
end

return node_children
