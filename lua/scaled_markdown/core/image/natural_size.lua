local IMAGE_READER_ENUM = require 'scaled_markdown.core.enums.image_reader_enum'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local png_size = require 'scaled_markdown.core.image.png_size'
local raster_size = require 'scaled_markdown.core.image.raster_size'
local svg_size = require 'scaled_markdown.core.image.svg_size'

local HEADER_LENGTH = 256 * 1024

---@class NaturalSizeProps
---@field version string
---@field width number?
---@field height number?

---@class natural_size
local natural_size = {}

---@type table<string, NaturalSizeProps>
local size_by_path = {}

---@param source ImageSourceProps
---@return number? width
---@return number? height
local function measure(source)
  if source.reader == IMAGE_READER_ENUM.PNG then
    return png_size.read(source.path)
  end
  local header = file_reader.read_prefix(source.path, HEADER_LENGTH) or ''
  if source.reader == IMAGE_READER_ENUM.SVG then
    return svg_size.read(header)
  end
  return raster_size.read(source.reader, header)
end

---@param source ImageSourceProps
---@return number? width
---@return number? height
function natural_size.read(source)
  local size = size_by_path[source.path]
  if not size or size.version ~= source.version then
    local width, height = measure(source)
    size = { version = source.version, width = width, height = height }
    size_by_path[source.path] = size
  end
  if (size.width or 0) <= 0 or (size.height or 0) <= 0 then return nil end
  return size.width, size.height
end

return natural_size
