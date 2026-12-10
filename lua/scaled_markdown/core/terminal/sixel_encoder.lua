local bit = require 'bit'
local color_math = require 'scaled_markdown.core.highlight.color_math'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local sixel_band_writer =
  require 'scaled_markdown.core.terminal.sixel_band_writer'
local terminal_escape = require 'scaled_markdown.core.terminal.terminal_escape'

local SEQUENCE_START = '\27P0;1;0q'
local RASTER_ATTRIBUTES_FORMAT = '"1;1;%d;%d'
local COLOR_DEFINITION_FORMAT = sixel_band_writer.COLOR_INTRODUCER
  .. '%d;2;%d;%d;%d'
local COLOR_SELECTION_FORMAT = sixel_band_writer.COLOR_INTRODUCER .. '%d'
local BAND_HEIGHT = sixel_band_writer.BAND_HEIGHT
local MAX_PERCENT = 100
local TRANSPARENT_INDEX = 0
local BACKGROUND_REGISTER = 255

---@class sixel_encoder
local sixel_encoder = {}

---@param channel_value number
---@return integer
local function to_percent(channel_value)
  return number_rounding.round(
    channel_value * MAX_PERCENT / color_math.MAX_CHANNEL_VALUE
  )
end

---@param register integer
---@param rgb number[]
---@return string
function sixel_encoder.define_color(register, rgb)
  return COLOR_DEFINITION_FORMAT:format(
    register,
    to_percent(rgb[1]),
    to_percent(rgb[2]),
    to_percent(rgb[3])
  )
end

---@param register integer
---@return string
function sixel_encoder.select_color(register)
  return COLOR_SELECTION_FORMAT:format(register)
end

---@param background_rgb integer[]
---@return string[]
local function build_background_register(background_rgb)
  return {
    sixel_encoder.define_color(BACKGROUND_REGISTER, background_rgb),
    sixel_encoder.select_color(BACKGROUND_REGISTER),
    sixel_band_writer.EMPTY_SIXEL,
    sixel_band_writer.CARRIAGE_RETURN,
  }
end

---@param pixel_indices integer[]
---@return table<integer, boolean> used_indices
---@return integer highest_index
local function collect_used_indices(pixel_indices)
  ---@type table<integer, boolean>
  local used_indices = {}
  local highest_index = TRANSPARENT_INDEX
  for _, index in ipairs(pixel_indices) do
    if index ~= TRANSPARENT_INDEX then
      used_indices[index] = true
      highest_index = math.max(highest_index, index)
    end
  end
  return used_indices, highest_index
end

---@param used_indices table<integer, boolean>
---@param palette integer[][]
---@return string[]
local function build_color_definitions(used_indices, palette)
  ---@type string[]
  local definitions = {}
  for index, rgb in ipairs(palette) do
    if used_indices[index] then
      definitions[#definitions + 1] = sixel_encoder.define_color(index - 1, rgb)
    end
  end
  return definitions
end

---@param width integer
---@param height integer
---@param body string
---@return string
function sixel_encoder.wrap(width, height, body)
  return SEQUENCE_START
    .. RASTER_ATTRIBUTES_FORMAT:format(width, height)
    .. body
    .. terminal_escape.STRING_TERMINATOR
end

---@param pixel_indices integer[]
---@param width integer
---@param height integer
---@param band_writer SixelBandWriterProps
---@param band_top integer
---@return string
local function encode_band(pixel_indices, width, height, band_writer, band_top)
  local mark = band_writer.mark
  for band_row = 0, math.min(BAND_HEIGHT, height - band_top) - 1 do
    local row_base = (band_top + band_row) * width
    local row_bit = bit.lshift(1, band_row)
    for column = 1, width do
      local index = pixel_indices[row_base + column]
      if index ~= TRANSPARENT_INDEX then
        mark(index - 1, column - 1, row_bit)
      end
    end
  end
  return band_writer.write()
end

---@param pixel_indices integer[]
---@param width integer
---@param height integer
---@param palette integer[][]
---@param background_rgb integer[]
---@return string
function sixel_encoder.encode(
  pixel_indices,
  width,
  height,
  palette,
  background_rgb
)
  local used_indices, highest_index = collect_used_indices(pixel_indices)
  local parts = build_background_register(background_rgb)
  vim.list_extend(parts, build_color_definitions(used_indices, palette))
  local band_writer = sixel_band_writer.new(width, highest_index)
  for band_top = 0, height - 1, BAND_HEIGHT do
    parts[#parts + 1] =
      encode_band(pixel_indices, width, height, band_writer, band_top)
  end
  return sixel_encoder.wrap(width, height, table.concat(parts))
end

return sixel_encoder
