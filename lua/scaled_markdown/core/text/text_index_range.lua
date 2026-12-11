---@class text_index_range
local text_index_range = {}

---@param first TextIndexRangeProps
---@param second TextIndexRangeProps
---@return boolean
function text_index_range.by_position(first, second)
  if first.start_index ~= second.start_index then
    return first.start_index < second.start_index
  end
  return first.end_index > second.end_index
end

return text_index_range
