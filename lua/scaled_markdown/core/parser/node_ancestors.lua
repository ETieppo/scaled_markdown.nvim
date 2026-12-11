---@class node_ancestors
local node_ancestors = {}

---@param node TSNode?
---@return fun(): TSNode?
local function iterate_outwards(node)
  local current = node
  return function()
    local result = current
    current = current and current:parent()
    return result
  end
end

---@param node TSNode
---@param node_type string
---@return integer
function node_ancestors.count_of_type(node, node_type)
  local count = 0
  for ancestor in iterate_outwards(node:parent()) do
    if ancestor:type() == node_type then count = count + 1 end
  end
  return count
end

---@param node TSNode?
---@param node_type string
---@return TSNode?
function node_ancestors.find_outermost_of_type(node, node_type)
  ---@type TSNode?
  local outermost = nil
  for current in iterate_outwards(node) do
    if current:type() == node_type then outermost = current end
  end
  return outermost
end

---@param node TSNode?
---@param node_types table<string, boolean>
---@return boolean
function node_ancestors.has_any_of_types(node, node_types)
  for current in iterate_outwards(node) do
    if node_types[current:type()] then return true end
  end
  return false
end

return node_ancestors
