local color_math = require 'scaled_markdown.core.highlight.color_math'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'

local TRANSPARENT_PIXEL = '\0\0\0\0'
local HALF_ALPHA_STEP = 0.5

---@class rgba_pixel
local rgba_pixel = {
  BYTES = #TRANSPARENT_PIXEL,
  TRANSPARENT = TRANSPARENT_PIXEL,
  MIN_VISIBLE_OPACITY = HALF_ALPHA_STEP / color_math.MAX_CHANNEL_VALUE,
}

---@param opacity number
---@return integer
function rgba_pixel.alpha(opacity)
  return number_rounding.round(opacity * color_math.MAX_CHANNEL_VALUE)
end

---@param rgb integer[]
---@param alpha integer
---@return string
function rgba_pixel.encode(rgb, alpha)
  return string.char(rgb[1], rgb[2], rgb[3], alpha)
end

return rgba_pixel
