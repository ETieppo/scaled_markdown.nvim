local expect = require 'harness.assertions'
local graphics_sixel_builder =
  require 'scaled_markdown.core.text_art.graphics_sixel_builder'
local spec = require 'harness.spec'

---@type string[]
local GRADIENT = { '#000000', '#ffffff' }
local BACKGROUND = '#000000'
local BACKGROUND_DEFINITION = '#255;2;0;0;0'
local OPAQUE_BACKGROUND = '#336699'
local OPAQUE_BACKGROUND_REGISTER_DEFINITION = '#255;2;20;40;60'
local OPAQUE_BACKGROUND_DEFINITION = '#0;2;20;40;60'

---@param sixel string
---@return string[]
local function color_definitions(sixel)
  ---@type string[]
  local definitions = {}
  for definition in sixel:gmatch '#%d+;2;%d+;%d+;%d+' do
    definitions[#definitions + 1] = definition
  end
  return definitions
end

spec.describe('graphics_sixel_builder', function()
  spec.it('maps gradient ends and coverage to blended colors', function()
    local sixel = graphics_sixel_builder.build(
      { width = 2, height = 1, values = { 1, 1 } },
      2,
      2,
      1,
      GRADIENT,
      BACKGROUND
    )
    expect.deep_equal(
      color_definitions(sixel),
      { BACKGROUND_DEFINITION, '#8;2;0;0;0', '#248;2;100;100;100' },
      'dark start and bright end'
    )
  end)

  spec.it('blends partial coverage with the background', function()
    local sixel = graphics_sixel_builder.build(
      { width = 1, height = 1, values = { 0.5 } },
      1,
      1,
      1,
      { '#ffffff' },
      '#000000'
    )
    expect.deep_equal(
      color_definitions(sixel),
      { BACKGROUND_DEFINITION, '#4;2;50;50;50' },
      'half'
    )
  end)

  spec.it('paints link ink from registers after the gradient', function()
    local sixel = graphics_sixel_builder.build(
      { width = 2, height = 1, values = { 1, 1 } },
      2,
      2,
      1,
      GRADIENT,
      BACKGROUND,
      {
        coverage = { width = 2, height = 1, values = { 0, 1 } },
        color = '#0000ff',
      }
    )
    expect.deep_equal(
      color_definitions(sixel),
      { BACKGROUND_DEFINITION, '#8;2;0;0;0', '#254;2;0;0;100' },
      'gradient start and the link below the background register'
    )
  end)

  spec.it('paints empty pixels and padding with the background', function()
    local sixel = graphics_sixel_builder.build(
      { width = 1, height = 1, values = { 0 } },
      1,
      2,
      2,
      GRADIENT,
      OPAQUE_BACKGROUND
    )
    expect.deep_equal(
      color_definitions(sixel),
      { OPAQUE_BACKGROUND_REGISTER_DEFINITION, OPAQUE_BACKGROUND_DEFINITION },
      'background register and palette entry'
    )
    expect.matches(sixel, '"1;1;2;2', 'padded raster size')
    expect.matches(sixel, '#0BB%-', 'every pixel painted with the background')
  end)
end)
