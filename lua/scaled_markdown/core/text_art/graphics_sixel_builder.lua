local color_math = require 'scaled_markdown.core.highlight.color_math'
local graphics_link_ink =
  require 'scaled_markdown.core.text_art.graphics_link_ink'
local gradient_position =
  require 'scaled_markdown.core.highlight.gradient_position'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local rgba_pixel = require 'scaled_markdown.core.raster.rgba_pixel'
local sixel_encoder = require 'scaled_markdown.core.terminal.sixel_encoder'

local GRADIENT_LEVELS = 31
local GRADIENT_LEVELS_WITH_PICTURES = 15
local COVERAGE_LEVELS = 8
local LINK_COVERAGE_LEVELS = 6
local BACKGROUND_INDEX = 1
local PALETTE_SIZE = 255

---@class graphics_sixel_builder
---@field MAX_PICTURE_COLORS integer
local graphics_sixel_builder = {
  MAX_PICTURE_COLORS = PALETTE_SIZE
    - BACKGROUND_INDEX
    - GRADIENT_LEVELS_WITH_PICTURES * COVERAGE_LEVELS
    - LINK_COVERAGE_LEVELS,
}

---@param palette integer[][]
---@param background_rgb integer[]
---@param link_color string
---@return integer link_palette_base
local function append_link_palette(palette, background_rgb, link_color)
  local link_rgb = color_math.hex_to_rgb(link_color)
  local link_palette_base = #palette
  for coverage_level = 1, LINK_COVERAGE_LEVELS do
    palette[link_palette_base + coverage_level] = color_math.lerp_rgb(
      background_rgb,
      link_rgb,
      coverage_level / LINK_COVERAGE_LEVELS
    )
  end
  return link_palette_base
end

---@param palette integer[][]
---@param background_rgb integer[]
---@return fun(color: string, coverage: number): integer
local function picture_palette_indexer(palette, background_rgb)
  ---@type table<string, integer>
  local index_by_pixel = {}
  return function(color, coverage)
    local alpha = rgba_pixel.alpha(coverage)
    if alpha == 0 then return BACKGROUND_INDEX end
    local pixel = color .. string.char(alpha)
    local index = index_by_pixel[pixel]
    if not index and #palette == PALETTE_SIZE then return #palette end
    if not index then
      index = #palette + 1
      palette[index] =
        color_math.lerp_rgb(background_rgb, { color:byte(1, -1) }, coverage)
      index_by_pixel[pixel] = index
    end
    return index
  end
end

---@param link_palette_base integer
---@param coverage number
---@return integer
local function link_palette_index(link_palette_base, coverage)
  local coverage_level = number_rounding.round(coverage * LINK_COVERAGE_LEVELS)
  if coverage_level == 0 then return BACKGROUND_INDEX end
  return link_palette_base + coverage_level
end

---@param gradient_colors string[]
---@param background_rgb integer[]
---@param gradient_levels integer
---@return integer[][]
local function build_palette(gradient_colors, background_rgb, gradient_levels)
  ---@type integer[][]
  local palette = { background_rgb }
  for gradient_level = 1, gradient_levels do
    local foreground_rgb = color_math.hex_to_rgb(
      color_math.interpolate_hex(
        gradient_colors,
        gradient_position.ratio(gradient_level - 1, gradient_levels)
      )
    )
    for coverage_level = 1, COVERAGE_LEVELS do
      palette[#palette + 1] = color_math.lerp_rgb(
        background_rgb,
        foreground_rgb,
        coverage_level / COVERAGE_LEVELS
      )
    end
  end
  return palette
end

---@param ink_width integer
---@param gradient_levels integer
---@return integer[]
local function build_column_palette_bases(ink_width, gradient_levels)
  ---@type integer[]
  local column_palette_bases = {}
  for column = 1, ink_width do
    local gradient_level = gradient_position.step(
      gradient_position.ratio(column - 1, ink_width),
      gradient_levels
    )
    column_palette_bases[column] = (gradient_level - 1) * COVERAGE_LEVELS
      + BACKGROUND_INDEX
  end
  return column_palette_bases
end

---@param bitmap CoverageBitmapProps
---@param ink_width integer
---@param image_width integer
---@param image_height integer
---@param gradient_colors string[]
---@param background_color string
---@param link_ink? GraphicsLinkInkProps
---@param picture_colors? table<integer, string>
---@return string
function graphics_sixel_builder.build(
  bitmap,
  ink_width,
  image_width,
  image_height,
  gradient_colors,
  background_color,
  link_ink,
  picture_colors
)
  local gradient_levels = picture_colors and GRADIENT_LEVELS_WITH_PICTURES
    or GRADIENT_LEVELS
  local column_palette_bases =
    build_column_palette_bases(ink_width, gradient_levels)
  local background_rgb = color_math.hex_to_rgb(background_color)
  local palette =
    build_palette(gradient_colors, background_rgb, gradient_levels)
  local link_palette_base = link_ink
      and append_link_palette(palette, background_rgb, link_ink.color)
    or #palette
  local picture_palette_index = picture_palette_indexer(palette, background_rgb)
  ---@type integer[]
  local pixel_indices = {}
  for row = 0, image_height - 1 do
    local row_base = row * image_width
    local bitmap_base = row * bitmap.width
    for column = 1, image_width do
      local coverage = (row < bitmap.height and column <= ink_width)
          and bitmap.values[bitmap_base + column]
        or 0
      local coverage_level = number_rounding.round(coverage * COVERAGE_LEVELS)
      local picture_color = picture_colors
        and picture_colors[bitmap_base + column]
      if picture_color and column <= ink_width then
        pixel_indices[row_base + column] =
          picture_palette_index(picture_color, coverage)
      elseif
        graphics_link_ink.covers(link_ink, bitmap_base + column, coverage)
      then
        pixel_indices[row_base + column] =
          link_palette_index(link_palette_base, coverage)
      else
        pixel_indices[row_base + column] = coverage_level == 0
            and BACKGROUND_INDEX
          or column_palette_bases[column] + coverage_level
      end
    end
  end
  return sixel_encoder.encode(
    pixel_indices,
    image_width,
    image_height,
    palette,
    background_rgb
  )
end

return graphics_sixel_builder
