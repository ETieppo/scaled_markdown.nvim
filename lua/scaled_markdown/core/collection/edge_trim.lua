---@class edge_trim
local edge_trim = {}

---@generic T
---@param items T[]
---@param is_blank fun(item: T): boolean
---@return T[]
function edge_trim.trim(items, is_blank)
  local first_index, last_index = 1, #items
  while first_index <= last_index and is_blank(items[first_index]) do
    first_index = first_index + 1
  end
  while last_index >= first_index and is_blank(items[last_index]) do
    last_index = last_index - 1
  end
  return vim.list_slice(items, first_index, last_index)
end

return edge_trim
