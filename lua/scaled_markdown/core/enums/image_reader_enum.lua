---@alias ImageReaderEnum 'png'|'jpeg'|'gif'|'webp'|'bmp'|'rsvg'|'svgz'

---@class ImageReaderEnumProps
---@field PNG ImageReaderEnum
---@field JPEG ImageReaderEnum
---@field GIF ImageReaderEnum
---@field WEBP ImageReaderEnum
---@field BMP ImageReaderEnum
---@field SVG ImageReaderEnum
---@field SVGZ ImageReaderEnum

---@type ImageReaderEnumProps
local IMAGE_READER_ENUM = {
  PNG = 'png',
  JPEG = 'jpeg',
  GIF = 'gif',
  WEBP = 'webp',
  BMP = 'bmp',
  SVG = 'rsvg',
  SVGZ = 'svgz',
}

return IMAGE_READER_ENUM
