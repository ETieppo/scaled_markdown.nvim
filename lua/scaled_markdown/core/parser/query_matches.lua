---@class query_matches
local query_matches = {}

---@param query vim.treesitter.Query
---@param root TSNode
---@param source integer|string
---@return table<string, TSNode>[]
function query_matches.collect(query, root, source)
  ---@type table<string, TSNode>[]
  local matches = {}
  for _, match in query:iter_matches(root, source) do
    ---@type table<string, TSNode>
    local node_by_capture = {}
    for id, nodes in pairs(match) do
      node_by_capture[query.captures[id]] = nodes[1]
    end
    matches[#matches + 1] = node_by_capture
  end
  return matches
end

return query_matches
