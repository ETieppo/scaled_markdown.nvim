local image_size = require 'scaled_markdown.core.image.image_size'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'

local MAX_HEIGHT_IN_FONT_SIZES = 8

---@class inlay_picture_size
local inlay_picture_size = {}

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
  local width =
    number_rounding.round_at_least(natural_width * ratio * css_scale, 1)
  local height =
    number_rounding.round_at_least(natural_height * ratio * css_scale, 1)
  if
    width > options.max_width
    or height > options.font_size * MAX_HEIGHT_IN_FONT_SIZES
  then
    return nil
  end
  return width, height
end

return inlay_picture_size
