---@class number_range
local number_range = {}

---@param value integer
---@param smallest integer
---@param largest integer
---@return integer
function number_range.clamp(value, smallest, largest)
  return math.max(smallest, math.min(value, largest))
end

return number_range
