local bit = require 'bit'
local ffi = require 'ffi'
local frame_palette = require 'scaled_markdown.core.image.frame_palette'
local playback_icon = require 'scaled_markdown.core.image.playback_icon'
local sixel_encoder = require 'scaled_markdown.core.terminal.sixel_encoder'

local MAX_COLORS = playback_icon.FRAME_COLORS
local BAND_HEIGHT = 6
local MAX_ROW_OVERHEAD = 8
local MIN_REPEAT_LENGTH = 4
local EMPTY_SIXEL = 63
local ZERO = 48
local REPEAT = 33
local COLOR = 35
local CARRIAGE_RETURN = 36
local NEXT_BAND = 45

---@class FrameEncoderProps
---@field encode fun(pixels: ffi.cdata*): string

---@class frame_encoder
local frame_encoder = {}

---@param output ffi.cdata*
---@param position integer
---@param number integer
---@return integer
local function write_number(output, position, number)
  local divisor = 1
  while divisor * 10 <= number do
    divisor = divisor * 10
  end
  while divisor >= 1 do
    output[position] = ZERO + math.floor(number / divisor) % 10
    position = position + 1
    divisor = divisor / 10
  end
  return position
end

---@param output ffi.cdata*
---@param position integer
---@param character integer
---@param length integer
---@return integer
local function write_run(output, position, character, length)
  if length >= MIN_REPEAT_LENGTH then
    output[position] = REPEAT
    position = write_number(output, position + 1, length)
    output[position] = character
    return position + 1
  end
  for offset = 0, length - 1 do
    output[position + offset] = character
  end
  return position + length
end

---@param output ffi.cdata*
---@param position integer
---@param row ffi.cdata*
---@param first integer
---@param last integer
---@return integer
local function write_row(output, position, row, first, last)
  position = write_run(output, position, EMPTY_SIXEL, first)
  local run_bits, run_length = row[first], 0
  for column = first, last do
    local column_bits = row[column]
    row[column] = 0
    if column_bits == run_bits then
      run_length = run_length + 1
    else
      position = write_run(output, position, EMPTY_SIXEL + run_bits, run_length)
      run_bits, run_length = column_bits, 1
    end
  end
  return write_run(output, position, EMPTY_SIXEL + run_bits, run_length)
end

---@param width integer
---@param height integer
---@return FrameEncoderProps
function frame_encoder.new(width, height)
  local register_by_pixel = ffi.new('uint8_t[?]', frame_palette.PIXEL_VALUES)
  local rows = ffi.new('uint8_t[?]', MAX_COLORS * width)
  local first_columns = ffi.new('int32_t[?]', MAX_COLORS)
  local last_columns = ffi.new('int32_t[?]', MAX_COLORS)
  local output = ffi.new('uint8_t[?]', MAX_COLORS * (width + MAX_ROW_OVERHEAD))

  ---@param pixels ffi.cdata*
  ---@param top integer
  local function collect_band(pixels, top)
    for register = 0, MAX_COLORS - 1 do
      first_columns[register] = width
      last_columns[register] = -1
    end
    for row = 0, math.min(BAND_HEIGHT, height - top) - 1 do
      local row_start = (top + row) * width
      local row_bit = bit.lshift(1, row)
      for column = 0, width - 1 do
        local register = register_by_pixel[pixels[row_start + column]]
        local cell = register * width + column
        rows[cell] = bit.bor(rows[cell], row_bit)
        if column < first_columns[register] then
          first_columns[register] = column
        end
        if column > last_columns[register] then
          last_columns[register] = column
        end
      end
    end
  end

  ---@return string
  local function write_band()
    local position = 0
    for register = 0, MAX_COLORS - 1 do
      if last_columns[register] >= 0 then
        if position > 0 then
          output[position] = CARRIAGE_RETURN
          position = position + 1
        end
        output[position] = COLOR
        position = write_number(output, position + 1, register)
        position = write_row(
          output,
          position,
          rows + register * width,
          first_columns[register],
          last_columns[register]
        )
      end
    end
    output[position] = NEXT_BAND
    return ffi.string(output, position + 1)
  end

  ---@type FrameEncoderProps
  return {
    encode = function(pixels)
      local palette = frame_palette.build(
        pixels,
        width * height,
        MAX_COLORS,
        register_by_pixel
      )
      ---@type string[]
      local parts = {}
      for index, rgb in ipairs(palette) do
        parts[index] = sixel_encoder.define_color(index - 1, rgb)
      end
      for top = 0, height - 1, BAND_HEIGHT do
        collect_band(pixels, top)
        parts[#parts + 1] = write_band()
      end
      return sixel_encoder.wrap(width, height, table.concat(parts))
    end,
  }
end

return frame_encoder
