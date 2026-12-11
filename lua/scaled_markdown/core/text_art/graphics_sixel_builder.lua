local color_math = require 'scaled_markdown.core.highlight.color_math'
local graphics_link_ink =
  require 'scaled_markdown.core.text_art.graphics_link_ink'
local gradient_position =
  require 'scaled_markdown.core.highlight.gradient_position'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local sixel_encoder = require 'scaled_markdown.core.terminal.sixel_encoder'

local GRADIENT_LEVELS = 31
local COVERAGE_LEVELS = 8
local LINK_COVERAGE_LEVELS = 6
local BACKGROUND_INDEX = 1
local LINK_PALETTE_BASE = BACKGROUND_INDEX + GRADIENT_LEVELS * COVERAGE_LEVELS

---@class graphics_sixel_builder
local graphics_sixel_builder = {}

---@param palette integer[][]
---@param background_rgb integer[]
---@param link_color string
local function append_link_palette(palette, background_rgb, link_color)
  local link_rgb = color_math.hex_to_rgb(link_color)
  for coverage_level = 1, LINK_COVERAGE_LEVELS do
    palette[LINK_PALETTE_BASE + coverage_level] = color_math.lerp_rgb(
      background_rgb,
      link_rgb,
      coverage_level / LINK_COVERAGE_LEVELS
    )
  end
end

---@param coverage number
---@return integer
local function link_palette_index(coverage)
  local coverage_level = number_rounding.round(coverage * LINK_COVERAGE_LEVELS)
  if coverage_level == 0 then return BACKGROUND_INDEX end
  return LINK_PALETTE_BASE + coverage_level
end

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
---@param link_ink? GraphicsLinkInkProps
---@return string
function graphics_sixel_builder.build(
  bitmap,
  ink_width,
  image_width,
  image_height,
  gradient_colors,
  background_color,
  link_ink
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
      if graphics_link_ink.covers(link_ink, bitmap_base + column, coverage) then
        pixel_indices[row_base + column] = link_palette_index(coverage)
      else
        pixel_indices[row_base + column] = coverage_level == 0
            and BACKGROUND_INDEX
          or column_palette_bases[column] + coverage_level
      end
    end
  end
  local palette = build_palette(gradient_colors, background_rgb)
  if link_ink then
    append_link_palette(palette, background_rgb, link_ink.color)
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
