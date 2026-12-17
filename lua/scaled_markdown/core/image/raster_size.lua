local IMAGE_READER_ENUM = require 'scaled_markdown.core.enums.image_reader_enum'
local bit = require 'bit'
local byte_reader = require 'scaled_markdown.core.file.byte_reader'

local MIN_HEADER_LENGTH = 30
local JPEG_FIRST_MARKER_OFFSET = 2
local JPEG_MARKER_START = 0xFF
local JPEG_HEIGHT_OFFSET = 5
local JPEG_WIDTH_OFFSET = 7
local JPEG_MARKER_LENGTH = 2
local JPEG_FIELD_BYTES = 2
local JPEG_FIRST_FRAME_MARKER = 0xC0
local JPEG_LAST_FRAME_MARKER = 0xCF
---@type table<integer, boolean>
local JPEG_OTHER_MARKERS = { [0xC4] = true, [0xC8] = true, [0xCC] = true }
local GIF_WIDTH_OFFSET = 6
local GIF_HEIGHT_OFFSET = 8
local BMP_WIDTH_OFFSET = 18
local BMP_HEIGHT_OFFSET = 22
local WEBP_FORMAT_FIRST = 13
local WEBP_FORMAT_LAST = 16
local WEBP_SIZE_MASK = 0x3FFF
local WEBP_SIZE_BITS = 14

---@alias RasterSizeReaderProps fun(header: string): integer?, integer?

---@class raster_size
local raster_size = {}

---@param marker integer
---@return boolean
local function is_frame_marker(marker)
  return marker >= JPEG_FIRST_FRAME_MARKER
    and marker <= JPEG_LAST_FRAME_MARKER
    and not JPEG_OTHER_MARKERS[marker]
end

---@param header string
---@param offset integer
---@return integer
local function read_jpeg_field(header, offset)
  return byte_reader.read_big_endian(header, offset, JPEG_FIELD_BYTES)
end

---@type RasterSizeReaderProps
local function read_jpeg(header)
  local offset = JPEG_FIRST_MARKER_OFFSET
  while
    offset + JPEG_WIDTH_OFFSET + 1 < #header
    and byte_reader.read_byte(header, offset) == JPEG_MARKER_START
  do
    if is_frame_marker(byte_reader.read_byte(header, offset + 1)) then
      return read_jpeg_field(header, offset + JPEG_WIDTH_OFFSET),
        read_jpeg_field(header, offset + JPEG_HEIGHT_OFFSET)
    end
    offset = offset
      + JPEG_MARKER_LENGTH
      + read_jpeg_field(header, offset + JPEG_MARKER_LENGTH)
  end
  return nil
end

---@type RasterSizeReaderProps
local function read_gif(header)
  return byte_reader.read_little_endian(header, GIF_WIDTH_OFFSET, 2),
    byte_reader.read_little_endian(header, GIF_HEIGHT_OFFSET, 2)
end

---@type RasterSizeReaderProps
local function read_bmp(header)
  return byte_reader.read_little_endian(header, BMP_WIDTH_OFFSET, 4),
    byte_reader.read_little_endian(header, BMP_HEIGHT_OFFSET, 4)
end

---@type table<string, RasterSizeReaderProps>
local WEBP_READERS = {
  ['VP8X'] = function(header)
    return byte_reader.read_little_endian(header, 24, 3) + 1,
      byte_reader.read_little_endian(header, 27, 3) + 1
  end,
  ['VP8L'] = function(header)
    local bits = byte_reader.read_little_endian(header, 21, 4)
    return bit.band(bits, WEBP_SIZE_MASK) + 1,
      bit.band(bit.rshift(bits, WEBP_SIZE_BITS), WEBP_SIZE_MASK) + 1
  end,
  ['VP8 '] = function(header)
    return bit.band(
      byte_reader.read_little_endian(header, 26, 2),
      WEBP_SIZE_MASK
    ),
      bit.band(byte_reader.read_little_endian(header, 28, 2), WEBP_SIZE_MASK)
  end,
}

---@type RasterSizeReaderProps
local function read_webp(header)
  local read = WEBP_READERS[header:sub(WEBP_FORMAT_FIRST, WEBP_FORMAT_LAST)]
  if not read then return nil end
  return read(header)
end

---@type table<string, RasterSizeReaderProps>
local SIZE_READERS = {
  [IMAGE_READER_ENUM.JPEG] = read_jpeg,
  [IMAGE_READER_ENUM.GIF] = read_gif,
  [IMAGE_READER_ENUM.BMP] = read_bmp,
  [IMAGE_READER_ENUM.WEBP] = read_webp,
}

---@param reader string
---@param header string
---@return integer? width
---@return integer? height
function raster_size.read(reader, header)
  local read = SIZE_READERS[reader]
  if not read or #header < MIN_HEADER_LENGTH then return nil end
  return read(header)
end

return raster_size
