---@class number_rounding
local number_rounding = {}

---@param value number
---@return integer
function number_rounding.round(value) return math.floor(value + 0.5) end

return number_rounding
