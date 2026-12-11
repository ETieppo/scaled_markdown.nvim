local READ_BINARY_MODE = 'rb'
local SIGNATURE = '\137PNG\r\n\26\n'
local HEADER_LENGTH = 24
local WIDTH_OFFSET = 17
local HEIGHT_OFFSET = 21
local BYTE_RANGE = 256

---@class png_size
local png_size = {}

---@param header string
---@param offset integer
---@return integer
local function read_integer(header, offset)
  local value = 0
  for index = offset, offset + 3 do
    value = value * BYTE_RANGE + header:byte(index)
  end
  return value
end

---@param path string
---@return integer? width
---@return integer? height
function png_size.read(path)
  local file = io.open(path, READ_BINARY_MODE)
  if not file then return nil end
  ---@type string
  local header = file:read(HEADER_LENGTH) or ''
  file:close()
  if #header < HEADER_LENGTH or header:sub(1, #SIGNATURE) ~= SIGNATURE then
    return nil
  end
  return read_integer(header, WIDTH_OFFSET), read_integer(header, HEIGHT_OFFSET)
end

return png_size
