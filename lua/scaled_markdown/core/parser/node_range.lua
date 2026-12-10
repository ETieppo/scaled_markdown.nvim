---@class node_range
local node_range = {}

---@param node TSNode
---@return TextRangeProps
function node_range.of(node)
  local start_row, start_col, end_row, end_col = node:range()
  return {
    start_row = start_row,
    start_col = start_col,
    end_row = end_row,
    end_col = end_col,
  }
end

---@param end_row integer
---@param end_col integer
---@return integer
function node_range.last_row(end_row, end_col)
  return end_col == 0 and end_row - 1 or end_row
end

return node_range
