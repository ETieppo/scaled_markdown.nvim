---@class index_range
local index_range = {}

---@param ranges TextIndexRangeProps[]
---@param index integer
---@return boolean
function index_range.any_contains(ranges, index)
  for _, range in ipairs(ranges) do
    if index >= range.start_index and index <= range.end_index then
      return true
    end
  end
  return false
end

return index_range
