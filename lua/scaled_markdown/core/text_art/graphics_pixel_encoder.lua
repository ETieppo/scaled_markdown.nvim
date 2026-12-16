local color_math = require 'scaled_markdown.core.highlight.color_math'
local graphics_link_ink =
  require 'scaled_markdown.core.text_art.graphics_link_ink'
local gradient_position =
  require 'scaled_markdown.core.highlight.gradient_position'
local rgba_pixel = require 'scaled_markdown.core.raster.rgba_pixel'

---@class graphics_pixel_encoder
local graphics_pixel_encoder = {}

---@param gradient_colors string[]
---@param ink_width integer
---@return integer[][]
local function build_column_colors(gradient_colors, ink_width)
  ---@type integer[][]
  local column_colors = {}
  for column = 1, ink_width do
    column_colors[column] = color_math.hex_to_rgb(
      color_math.interpolate_hex(
        gradient_colors,
        gradient_position.ratio(column - 1, ink_width)
      )
    )
  end
  return column_colors
end

---@param bitmap CoverageBitmapProps
---@param ink_width integer
---@param image_width integer
---@param image_height integer
---@param gradient_colors string[]
---@param link_ink? GraphicsLinkInkProps
---@param picture_colors? table<integer, string>
---@return string
function graphics_pixel_encoder.encode_rgba(
  bitmap,
  ink_width,
  image_width,
  image_height,
  gradient_colors,
  link_ink,
  picture_colors
)
  local column_colors = build_column_colors(gradient_colors, ink_width)
  local link_rgb = link_ink and color_math.hex_to_rgb(link_ink.color)
  local transparent_row = rgba_pixel.TRANSPARENT:rep(image_width)
  ---@type string[]
  local rows = {}
  for row = 0, image_height - 1 do
    if row >= bitmap.height then
      rows[row + 1] = transparent_row
    else
      ---@type string[]
      local pixels = {}
      local row_base = row * bitmap.width
      for column = 1, image_width do
        local coverage = column <= ink_width
            and bitmap.values[row_base + column]
          or 0
        local alpha = rgba_pixel.alpha(coverage)
        local picture_color = picture_colors
          and picture_colors[row_base + column]
        if alpha > 0 and picture_color then
          pixels[column] = picture_color .. string.char(alpha)
        elseif alpha > 0 then
          local is_link =
            graphics_link_ink.covers(link_ink, row_base + column, coverage)
          pixels[column] = rgba_pixel.encode(
            is_link and link_rgb or column_colors[column],
            alpha
          )
        else
          pixels[column] = rgba_pixel.TRANSPARENT
        end
      end
      rows[row + 1] = table.concat(pixels)
    end
  end
  return table.concat(rows)
end

return graphics_pixel_encoder
