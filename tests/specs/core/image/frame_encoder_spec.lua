local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local ffi = require 'ffi'
local frame_encoder = require 'scaled_markdown.core.image.frame_encoder'
local playback_icon = require 'scaled_markdown.core.image.playback_icon'
local sixel_header = require 'scaled_markdown.core.terminal.sixel_header'
local spec = require 'harness.spec'

local RED = 0xf800
local BLUE = 0x001f
local COLOR_COUNT = 200
local COLOR_STEP = 323
local MAX_ROUNDING = 2

---@param width integer
---@param height integer
---@param choose fun(column: integer, row: integer): integer
---@return string frame
---@return ffi.cdata* pixels
local function encode(width, height, choose)
  local pixels = ffi.new('uint16_t[?]', width * height)
  for row = 0, height - 1 do
    for column = 0, width - 1 do
      pixels[row * width + column] = choose(column, row)
    end
  end
  return frame_encoder.new(width, height).encode(pixels), pixels
end

---@param pixel integer
---@return integer[]
local function to_rgb(pixel)
  return {
    math.floor(pixel / 2048) * 255 / 31,
    math.floor(pixel / 32) % 64 * 255 / 63,
    pixel % 32 * 255 / 31,
  }
end

---@param frame string
---@return string
local function decode(frame)
  local path = vim.fn.tempname()
  local file = assert(io.open(path, 'wb'))
  file:write(frame)
  file:close()
  local result = vim
    .system({ 'magick', 'sixel:' .. path, '-depth', '8', 'rgb:-' }, { text = false })
    :wait()
  vim.fn.delete(path)
  return result.stdout or ''
end

spec.describe('frame_encoder', function()
  spec.it('draws a frame band by band and color by color', function()
    local frame = encode(
      8,
      7,
      function(column) return column < 4 and RED or BLUE end
    )
    expect.equal(
      frame,
      '\27P0;1;0q"1;1;8;7#0;2;0;0;100#1;2;100;0;0'
        .. '#0!4?!4~$#1!4~-'
        .. '#0!4?!4@$#1!4@-'
        .. '\27\\',
      'sixel'
    )
  end)

  spec.it('draws each pixel in its color', function()
    spec.skip_unless(environment.has_executable 'magick', 'needs ImageMagick')
    for _, size in ipairs { { 61, 47 }, { 1203, 6 }, { 7, 400 } } do
      local width, height = size[1], size[2]
      math.randomseed(1)
      local frame, pixels = encode(
        width,
        height,
        function() return math.random(0, COLOR_COUNT - 1) * COLOR_STEP end
      )
      local decoded = decode(frame)
      expect.equal(#decoded, width * height * 3, 'size')
      local worst = 0
      for index = 0, width * height - 1 do
        for channel, value in ipairs(to_rgb(pixels[index])) do
          local drawn = decoded:byte(index * 3 + channel) or -255
          worst = math.max(worst, math.abs(drawn - value))
        end
      end
      expect.truthy(worst <= MAX_ROUNDING, 'colors, off by ' .. worst)
    end
  end)

  spec.it('draws a frame alike after a different one', function()
    local encoder = frame_encoder.new(2, 1)
    local red_and_blue = ffi.new('uint16_t[2]', { RED, BLUE })
    local red = ffi.new('uint16_t[2]', { RED, RED })
    local first = encoder.encode(red_and_blue)
    encoder.encode(red)
    expect.equal(encoder.encode(red_and_blue), first, 'sixel')
  end)

  spec.it('leaves room for the playback icon', function()
    spec.skip_unless(environment.has_executable 'magick', 'needs ImageMagick')
    local frame, pixels = encode(
      120,
      120,
      function() return math.random(0, COLOR_COUNT - 1) * COLOR_STEP end
    )
    local width, height = sixel_header.read(frame)
    expect.deep_equal({ width, height }, { 120, 120 }, 'size')
    local drawn = decode(playback_icon.draw(frame, playback_icon.PLAY, 1))
    local middle = (60 * 120 + 60) * 3
    expect.deep_equal({ drawn:byte(middle + 1, middle + 3) }, {
      255,
      255,
      255,
    }, 'icon')
    for channel, value in ipairs(to_rgb(pixels[0])) do
      local difference = math.abs(drawn:byte(channel) - value)
      expect.truthy(difference <= MAX_ROUNDING, 'picture')
    end
  end)
end)
