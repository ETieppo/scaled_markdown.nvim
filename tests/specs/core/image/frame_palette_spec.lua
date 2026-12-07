local expect = require 'harness.assertions'
local ffi = require 'ffi'
local frame_palette = require 'scaled_markdown.core.image.frame_palette'
local spec = require 'harness.spec'

local BLACK = 0x0000
local RED = 0xf800
local GREEN = 0x07e0
local BLUE = 0x001f
local WHITE = 0xffff

---@param pixels integer[]
---@param max_colors integer
---@return number[][] palette
---@return integer[] registers
local function build(pixels, max_colors)
  local register_by_pixel = ffi.new('uint8_t[?]', frame_palette.PIXEL_VALUES)
  local palette = frame_palette.build(
    ffi.new('uint16_t[?]', #pixels, pixels),
    #pixels,
    max_colors,
    register_by_pixel
  )
  ---@type integer[]
  local registers = {}
  for index, pixel in ipairs(pixels) do
    registers[index] = register_by_pixel[pixel]
  end
  return palette, registers
end

spec.describe('frame_palette', function()
  spec.it('keeps every color when there are few', function()
    local pixels = { RED, BLUE, RED, WHITE, GREEN, BLACK }
    local palette, registers = build(pixels, 16)
    expect.equal(#palette, 5, 'colors')
    ---@type number[][]
    local drawn = {}
    for index, register in ipairs(registers) do
      drawn[index] = palette[register + 1]
    end
    expect.deep_equal(drawn, {
      { 255, 0, 0 },
      { 0, 0, 255 },
      { 255, 0, 0 },
      { 255, 255, 255 },
      { 0, 255, 0 },
      { 0, 0, 0 },
    }, 'each pixel keeps its color')
  end)

  spec.it('joins the colors that are closest when there are many', function()
    local palette, registers = build({ RED, RED - 0x0800, BLUE, BLUE - 1 }, 2)
    expect.equal(#palette, 2, 'colors')
    expect.equal(registers[1], registers[2], 'reds')
    expect.equal(registers[3], registers[4], 'blues')
    expect.truthy(registers[1] ~= registers[3], 'red and blue')
  end)

  spec.it('never uses more colors than it may', function()
    ---@type integer[]
    local pixels = {}
    for pixel = 0, frame_palette.PIXEL_VALUES - 1 do
      pixels[pixel + 1] = pixel
    end
    local palette, registers = build(pixels, 254)
    expect.equal(#palette, 254, 'colors')
    for _, register in ipairs(registers) do
      if register >= 254 then
        expect.equal(register, 253, 'highest register')
      end
    end
  end)

  spec.it('starts anew for each frame', function()
    build({ RED, GREEN, BLUE }, 16)
    expect.deep_equal(build({ WHITE }, 16), { { 255, 255, 255 } }, 'colors')
  end)
end)
