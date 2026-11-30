local font_binary_reader =
  require 'scaled_markdown.core.font.font_binary_reader'

local SMALL_INTEGER_FIRST = 32
local SMALL_INTEGER_LAST = 246
local SMALL_INTEGER_BIAS = 139
local POSITIVE_INTEGER_FIRST = 247
local POSITIVE_INTEGER_LAST = 250
local NEGATIVE_INTEGER_FIRST = 251
local NEGATIVE_INTEGER_LAST = 254
local TWO_BYTE_INTEGER_BIAS = 108
local BYTE_RANGE = 256

---@class compact_font_integer_operand
local compact_font_integer_operand = {}

---@param data string
---@param offset integer
---@param first_byte integer
---@return integer?
---@return integer
function compact_font_integer_operand.read(data, offset, first_byte)
  if first_byte >= SMALL_INTEGER_FIRST and first_byte <= SMALL_INTEGER_LAST then
    return first_byte - SMALL_INTEGER_BIAS, offset + 1
  end
  if
    first_byte >= POSITIVE_INTEGER_FIRST
    and first_byte <= POSITIVE_INTEGER_LAST
  then
    return (first_byte - POSITIVE_INTEGER_FIRST) * BYTE_RANGE
      + font_binary_reader.read_uint8(data, offset + 1)
      + TWO_BYTE_INTEGER_BIAS,
      offset + 2
  end
  if
    first_byte >= NEGATIVE_INTEGER_FIRST
    and first_byte <= NEGATIVE_INTEGER_LAST
  then
    return -(first_byte - NEGATIVE_INTEGER_FIRST) * BYTE_RANGE
      - font_binary_reader.read_uint8(data, offset + 1)
      - TWO_BYTE_INTEGER_BIAS,
      offset + 2
  end
  return nil, offset
end

return compact_font_integer_operand
