local bit = require 'bit'
local ffi = require 'ffi'
local frame_palette = require 'scaled_markdown.core.image.frame_palette'
local playback_icon = require 'scaled_markdown.core.image.playback_icon'
local sixel_band_writer =
  require 'scaled_markdown.core.terminal.sixel_band_writer'
local sixel_encoder = require 'scaled_markdown.core.terminal.sixel_encoder'

local MAX_COLORS = playback_icon.FRAME_COLORS
local BAND_HEIGHT = sixel_band_writer.BAND_HEIGHT

---@class FrameEncoderProps
---@field encode fun(pixels: ffi.cdata*): string

---@class frame_encoder
local frame_encoder = {}

---@param width integer
---@param height integer
---@return FrameEncoderProps
function frame_encoder.new(width, height)
  local register_by_pixel = ffi.new('uint8_t[?]', frame_palette.PIXEL_VALUES)
  local band_writer = sixel_band_writer.new(width, MAX_COLORS)
  local mark = band_writer.mark

  ---@param pixels ffi.cdata*
  ---@param top integer
  ---@return string
  local function encode_band(pixels, top)
    for row = 0, math.min(BAND_HEIGHT, height - top) - 1 do
      local row_start = (top + row) * width
      local row_bit = bit.lshift(1, row)
      for column = 0, width - 1 do
        mark(register_by_pixel[pixels[row_start + column]], column, row_bit)
      end
    end
    return band_writer.write()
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
        parts[#parts + 1] = encode_band(pixels, top)
      end
      return sixel_encoder.wrap(width, height, table.concat(parts))
    end,
  }
end

return frame_encoder
