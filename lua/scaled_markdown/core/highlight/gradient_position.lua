local number_rounding = require 'scaled_markdown.core.math.number_rounding'

---@class gradient_position
local gradient_position = {}

---@param ratio number
---@return number
function gradient_position.clamp_ratio(ratio)
  return math.min(1, math.max(0, ratio))
end

---@param offset integer
---@param length integer
---@return number
function gradient_position.ratio(offset, length)
  return length > 1 and offset / (length - 1) or 0
end

---@param ratio number
---@param step_count integer
---@return integer
function gradient_position.step(ratio, step_count)
  return number_rounding.round(
    gradient_position.clamp_ratio(ratio) * (step_count - 1)
  ) + 1
end

return gradient_position
