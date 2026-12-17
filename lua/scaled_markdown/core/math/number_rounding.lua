---@class number_rounding
local number_rounding = {}

---@param value number
---@return integer
function number_rounding.round(value) return math.floor(value + 0.5) end

---@param value number
---@param minimum integer
---@return integer
function number_rounding.round_at_least(value, minimum)
  return math.max(minimum, number_rounding.round(value))
end

return number_rounding
