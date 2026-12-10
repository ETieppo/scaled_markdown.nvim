local bit = require 'bit'
local ffi = require 'ffi'

local REPEAT_INTRODUCER = '!'
local COLOR_INTRODUCER = '#'
local CARRIAGE_RETURN = '$'
local NEXT_BAND = '-'
local EMPTY_SIXEL = '?'
local BAND_HEIGHT = 6
local MIN_REPEAT_LENGTH = 4
local MAX_PASS_OVERHEAD = 8
local DECIMAL_BASE = 10
local ZERO_BYTE = string.byte '0'
local REPEAT_BYTE = REPEAT_INTRODUCER:byte()
local COLOR_BYTE = COLOR_INTRODUCER:byte()
local CARRIAGE_RETURN_BYTE = CARRIAGE_RETURN:byte()
local NEXT_BAND_BYTE = NEXT_BAND:byte()
local EMPTY_SIXEL_BYTE = EMPTY_SIXEL:byte()

---@class sixel_band_writer
local sixel_band_writer = {
  BAND_HEIGHT = BAND_HEIGHT,
  COLOR_INTRODUCER = COLOR_INTRODUCER,
  CARRIAGE_RETURN = CARRIAGE_RETURN,
  NEXT_BAND = NEXT_BAND,
  EMPTY_SIXEL = EMPTY_SIXEL,
}

---@param output ffi.cdata*
---@param position integer
---@param number integer
---@return integer
local function write_number(output, position, number)
  local divisor = 1
  while divisor * DECIMAL_BASE <= number do
    divisor = divisor * DECIMAL_BASE
  end
  while divisor >= 1 do
    output[position] = ZERO_BYTE + math.floor(number / divisor) % DECIMAL_BASE
    position = position + 1
    divisor = divisor / DECIMAL_BASE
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
    output[position] = REPEAT_BYTE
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
  position = write_run(output, position, EMPTY_SIXEL_BYTE, first)
  local run_bits, run_length = row[first], 0
  for column = first, last do
    local column_bits = row[column]
    row[column] = 0
    if column_bits == run_bits then
      run_length = run_length + 1
    else
      position =
        write_run(output, position, EMPTY_SIXEL_BYTE + run_bits, run_length)
      run_bits, run_length = column_bits, 1
    end
  end
  return write_run(output, position, EMPTY_SIXEL_BYTE + run_bits, run_length)
end

---@param left integer
---@param values integer[]
---@return string
function sixel_band_writer.encode_row(left, values)
  local last = left + #values - 1
  local row = ffi.new('uint8_t[?]', last + 2)
  for index, value in ipairs(values) do
    row[left + index - 1] = value
  end
  local output = ffi.new('uint8_t[?]', last + 2 + MAX_PASS_OVERHEAD)
  return ffi.string(output, write_row(output, 0, row, left, last))
end

---@param width integer
---@param register_count integer
---@return SixelBandWriterProps
function sixel_band_writer.new(width, register_count)
  local rows = ffi.new('uint8_t[?]', register_count * width)
  local first_columns = ffi.new('int32_t[?]', register_count)
  local last_columns = ffi.new('int32_t[?]', register_count)
  local output =
    ffi.new('uint8_t[?]', register_count * (width + MAX_PASS_OVERHEAD) + 1)
  for register = 0, register_count - 1 do
    first_columns[register] = width
    last_columns[register] = -1
  end

  ---@type SixelBandWriterProps
  return {
    mark = function(register, column, row_bit)
      local cell = register * width + column
      rows[cell] = bit.bor(rows[cell], row_bit)
      if column < first_columns[register] then
        first_columns[register] = column
      end
      if column > last_columns[register] then
        last_columns[register] = column
      end
    end,
    write = function()
      local position = 0
      for register = 0, register_count - 1 do
        local last_column = last_columns[register]
        if last_column >= 0 then
          if position > 0 then
            output[position] = CARRIAGE_RETURN_BYTE
            position = position + 1
          end
          output[position] = COLOR_BYTE
          position = write_number(output, position + 1, register)
          position = write_row(
            output,
            position,
            rows + register * width,
            first_columns[register],
            last_column
          )
          first_columns[register], last_columns[register] = width, -1
        end
      end
      output[position] = NEXT_BAND_BYTE
      return ffi.string(output, position + 1)
    end,
  }
end

return sixel_band_writer
