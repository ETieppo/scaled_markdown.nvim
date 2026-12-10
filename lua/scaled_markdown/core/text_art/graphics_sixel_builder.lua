local color_math = require 'scaled_markdown.core.highlight.color_math'
local gradient_position =
  require 'scaled_markdown.core.highlight.gradient_position'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local sixel_encoder = require 'scaled_markdown.core.terminal.sixel_encoder'

local GRADIENT_LEVELS = 31
local COVERAGE_LEVELS = 8
local BACKGROUND_INDEX = 1

---@class graphics_sixel_builder
local graphics_sixel_builder = {}

---@param gradient_colors string[]
---@param background_rgb integer[]
---@return integer[][]
local function build_palette(gradient_colors, background_rgb)
  ---@type integer[][]
  local palette = { background_rgb }
  for gradient_level = 1, GRADIENT_LEVELS do
    local foreground_rgb = color_math.hex_to_rgb(
      color_math.interpolate_hex(
        gradient_colors,
        gradient_position.ratio(gradient_level - 1, GRADIENT_LEVELS)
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
---@return integer[]
local function build_column_palette_bases(ink_width)
  ---@type integer[]
  local column_palette_bases = {}
  for column = 1, ink_width do
    local gradient_level = gradient_position.step(
      gradient_position.ratio(column - 1, ink_width),
      GRADIENT_LEVELS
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
---@return string
function graphics_sixel_builder.build(
  bitmap,
  ink_width,
  image_width,
  image_height,
  gradient_colors,
  background_color
)
  local column_palette_bases = build_column_palette_bases(ink_width)
  local background_rgb = color_math.hex_to_rgb(background_color)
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
      pixel_indices[row_base + column] = coverage_level == 0
          and BACKGROUND_INDEX
        or column_palette_bases[column] + coverage_level
    end
  end
  return sixel_encoder.encode(
    pixel_indices,
    image_width,
    image_height,
    build_palette(gradient_colors, background_rgb),
    background_rgb
  )
end

return graphics_sixel_builder
