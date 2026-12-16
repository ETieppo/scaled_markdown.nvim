local image_size = require 'scaled_markdown.core.image.image_size'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'

local MAX_HEIGHT_IN_FONT_SIZES = 8

---@class inlay_picture_size
local inlay_picture_size = {}

---@param length number
---@return integer
local function to_pixels(length)
  return math.max(1, number_rounding.round(length))
end

---@param natural_width number
---@param natural_height number
---@param attributes { width?: string, height?: string }
---@param options InlinePictureOptionsProps
---@return integer? width
---@return integer? height
function inlay_picture_size.resolve(
  natural_width,
  natural_height,
  attributes,
  options
)
  local css_scale = options.font_size / options.css_font_size
  local css_width =
    image_size.parse_length(attributes.width, options.max_width / css_scale)
  local css_height = not css_width
    and image_size.parse_height(attributes.height)
  local ratio = css_width and css_width / natural_width
    or css_height and css_height / natural_height
    or 1
  local width = to_pixels(natural_width * ratio * css_scale)
  local height = to_pixels(natural_height * ratio * css_scale)
  if
    width > options.max_width
    or height > options.font_size * MAX_HEIGHT_IN_FONT_SIZES
  then
    return nil
  end
  return width, height
end

return inlay_picture_size
