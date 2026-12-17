local byte_reader = require 'scaled_markdown.core.file.byte_reader'
local file_reader = require 'scaled_markdown.core.file.file_reader'

local SIGNATURE = '\137PNG\r\n\26\n'
local HEADER_LENGTH = 24
local WIDTH_OFFSET = 16
local HEIGHT_OFFSET = 20
local SIZE_BYTES = 4

---@class png_size
local png_size = {}

---@param path string
---@return integer? width
---@return integer? height
function png_size.read(path)
  local header = file_reader.read_prefix(path, HEADER_LENGTH) or ''
  if #header < HEADER_LENGTH or header:sub(1, #SIGNATURE) ~= SIGNATURE then
    return nil
  end
  return byte_reader.read_big_endian(header, WIDTH_OFFSET, SIZE_BYTES),
    byte_reader.read_big_endian(header, HEIGHT_OFFSET, SIZE_BYTES)
end

return png_size
