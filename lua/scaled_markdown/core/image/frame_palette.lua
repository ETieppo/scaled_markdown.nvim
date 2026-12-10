local bit = require 'bit'
local color_math = require 'scaled_markdown.core.highlight.color_math'
local ffi = require 'ffi'

local PIXEL_VALUES = 65536
local BYTES_PER_COUNT = 4
local MAX_CHANNEL_VALUE = color_math.MAX_CHANNEL_VALUE
---@type ChannelProps[]
local CHANNELS = {
  { shift = 11, mask = 31 },
  { shift = 5, mask = 63 },
  { shift = 0, mask = 31 },
}

---@class ChannelProps
---@field shift integer
---@field mask integer

---@class ColorBoxProps
---@field first integer
---@field last integer
---@field means number[]
---@field widest_channel ChannelProps
---@field widest_mean number
---@field error number

---@class frame_palette
local frame_palette = { PIXEL_VALUES = PIXEL_VALUES }

local count_by_pixel = ffi.new('uint32_t[?]', PIXEL_VALUES)
local distinct_pixels = ffi.new('uint16_t[?]', PIXEL_VALUES)

---@param pixel integer
---@param channel ChannelProps
---@return number
local function read_channel(pixel, channel)
  return bit.band(bit.rshift(pixel, channel.shift), channel.mask)
    * MAX_CHANNEL_VALUE
    / channel.mask
end

---@param pixels ffi.cdata*
---@param pixel_count integer
---@return integer
local function collect_distinct(pixels, pixel_count)
  ffi.fill(count_by_pixel, PIXEL_VALUES * BYTES_PER_COUNT)
  for index = 0, pixel_count - 1 do
    local pixel = pixels[index]
    count_by_pixel[pixel] = count_by_pixel[pixel] + 1
  end
  local distinct_count = 0
  for pixel = 0, PIXEL_VALUES - 1 do
    if count_by_pixel[pixel] > 0 then
      distinct_pixels[distinct_count] = pixel
      distinct_count = distinct_count + 1
    end
  end
  return distinct_count
end

---@param first integer
---@param last integer
---@param channel ChannelProps
---@return number mean
---@return number error
local function measure_channel(first, last, channel)
  local weight, sum, square_sum = 0, 0, 0
  for index = first, last do
    local pixel = distinct_pixels[index]
    local count = count_by_pixel[pixel]
    local value = read_channel(pixel, channel)
    weight = weight + count
    sum = sum + count * value
    square_sum = square_sum + count * value * value
  end
  return sum / weight, square_sum - sum * sum / weight
end

---@param first integer
---@param last integer
---@return ColorBoxProps
local function build_box(first, last)
  ---@type ColorBoxProps
  local box = {
    first = first,
    last = last,
    means = {},
    widest_channel = CHANNELS[1],
    widest_mean = 0,
    error = -1,
  }
  for index, channel in ipairs(CHANNELS) do
    local mean, channel_error = measure_channel(first, last, channel)
    box.means[index] = mean
    if channel_error > box.error then
      box.error = channel_error
      box.widest_channel = channel
      box.widest_mean = mean
    end
  end
  if first == last then box.error = 0 end
  return box
end

---@param box ColorBoxProps
---@return integer
local function partition(box)
  local boundary = box.first
  for index = box.first, box.last do
    local pixel = distinct_pixels[index]
    if read_channel(pixel, box.widest_channel) <= box.widest_mean then
      distinct_pixels[index] = distinct_pixels[boundary]
      distinct_pixels[boundary] = pixel
      boundary = boundary + 1
    end
  end
  return boundary
end

---@param boxes ColorBoxProps[]
---@return integer?
local function find_worst(boxes)
  ---@type integer?
  local worst = nil
  local worst_error = 0
  for index, box in ipairs(boxes) do
    if box.error > worst_error then
      worst, worst_error = index, box.error
    end
  end
  return worst
end

---@param distinct_count integer
---@param max_colors integer
---@return ColorBoxProps[]
local function split_boxes(distinct_count, max_colors)
  local boxes = { build_box(0, distinct_count - 1) }
  while #boxes < max_colors do
    local worst = find_worst(boxes)
    if not worst then break end
    local box = boxes[worst]
    local boundary = partition(box)
    if boundary > box.first and boundary <= box.last then
      boxes[worst] = build_box(box.first, boundary - 1)
      boxes[#boxes + 1] = build_box(boundary, box.last)
    else
      box.error = 0
    end
  end
  return boxes
end

---@param pixels ffi.cdata*
---@param pixel_count integer
---@param max_colors integer
---@param register_by_pixel ffi.cdata*
---@return number[][]
function frame_palette.build(pixels, pixel_count, max_colors, register_by_pixel)
  local distinct_count = collect_distinct(pixels, pixel_count)
  ---@type number[][]
  local palette = {}
  for register, box in ipairs(split_boxes(distinct_count, max_colors)) do
    palette[register] = box.means
    for index = box.first, box.last do
      register_by_pixel[distinct_pixels[index]] = register - 1
    end
  end
  return palette
end

return frame_palette
