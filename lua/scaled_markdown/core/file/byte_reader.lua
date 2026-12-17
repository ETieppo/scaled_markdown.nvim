local BYTE_RANGE = 256

---@class byte_reader
local byte_reader = {}

---@param data string
---@param offset integer
---@return integer
function byte_reader.read_byte(data, offset) return data:byte(offset + 1) or 0 end

---@param data string
---@param offset integer
---@param byte_count integer
---@return integer
function byte_reader.read_big_endian(data, offset, byte_count)
  local value = 0
  for index = 0, byte_count - 1 do
    value = value * BYTE_RANGE + byte_reader.read_byte(data, offset + index)
  end
  return value
end

---@param data string
---@param offset integer
---@param byte_count integer
---@return integer
function byte_reader.read_little_endian(data, offset, byte_count)
  local value = 0
  for index = byte_count - 1, 0, -1 do
    value = value * BYTE_RANGE + byte_reader.read_byte(data, offset + index)
  end
  return value
end

return byte_reader
