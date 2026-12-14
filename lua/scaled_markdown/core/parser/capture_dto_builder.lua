---@class capture_dto_builder
local capture_dto_builder = {}

---@param source integer|string
---@param capture_name string
---@param node TSNode
---@return CaptureDto
function capture_dto_builder.build(source, capture_name, node)
  local start_row, start_col, end_row, end_col = node:range()
  return {
    name = capture_name,
    node = node,
    start_row = start_row,
    start_col = start_col,
    end_row = end_row,
    end_col = end_col,
    text = vim.treesitter.get_node_text(node, source),
  }
end

return capture_dto_builder
