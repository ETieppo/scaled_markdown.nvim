local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local graphics_inlay = require 'scaled_markdown.core.text_art.graphics_inlay'
local graphics_pixel_encoder =
  require 'scaled_markdown.core.text_art.graphics_pixel_encoder'
local graphics_sixel_builder =
  require 'scaled_markdown.core.text_art.graphics_sixel_builder'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local text_line_layout = require 'scaled_markdown.core.layout.text_line_layout'

local FONT_SIZE = 4
local RED = '\255\0\0'
local GREEN = '\0\255\0'
---@type FontFaceProps
local FACE = {
  units_per_em = 1,
  ascender = 1,
  descender = 0,
  line_gap = 0,
  find_glyph_index = function(codepoint) return codepoint end,
  advance_width = function() return 1 end,
  kerning = function() return 0 end,
  load_outline = function() return { commands = {} } end,
}
---@type string[]
local WHITE_GRADIENT = { '#ffffff' }

---@param keeps_colors boolean
---@param max_colors? integer
---@return GraphicsInlayProps? inlay
---@return string command
local function load_tall_picture(keeps_colors, max_colors)
  local path = vim.fn.tempname() .. '.png'
  generated_cache_folder.write_png(path, 1, 20)
  local used_command = ''
  stub.replace(process_runner, 'run_sync', function(command)
    used_command = table.concat(command, ' ')
    local pixel = keeps_colors and RED .. '\128' or '\128'
    return { code = 0, stdout = pixel:rep(20) }
  end)
  local inlays = graphics_inlay.load_all(
    { path },
    FONT_SIZE,
    10,
    { keeps_colors },
    max_colors
  )
  return inlays and inlays[1], used_command
end

spec.describe('graphics picture colors', function()
  spec.it('loads an image taller than a formula with its colors', function()
    expect.is_nil(load_tall_picture(false), 'formula')
    local inlay, command = load_tall_picture(true)
    expect.equal(inlay and inlay.coverage, ('\128'):rep(20), 'coverage')
    expect.equal(inlay and inlay.pixels, (RED .. '\128'):rep(20), 'pixels')
    expect.falsy(command:find('-colors', 1, true), 'every color')
  end)

  spec.it('limits the colors where the palette is small', function()
    local _, command = load_tall_picture(true, 30)
    expect.matches(command, '%-colors 30', 'limit')
  end)

  spec.it('keeps the color of each pixel it draws', function()
    local bitmap = { width = 2, height = 1, values = { 0, 0 } }
    local picture_colors = {}
    local inlays = {
      {
        width = 2,
        coverage = '\0\255',
        pixels = RED .. '\0' .. GREEN .. '\255',
        baseline = 1,
        first_row = 0,
        last_row = 0,
      },
    }
    local layout = text_line_layout.layout(
      graphics_inlay.extend_face(FACE, inlays, 1),
      graphics_inlay.character(1)
    )
    graphics_inlay.draw_line(
      bitmap,
      inlays,
      layout.placements,
      1,
      1,
      picture_colors
    )
    expect.deep_equal(bitmap.values, { 0, 1 }, 'coverage')
    expect.equal(picture_colors[2], GREEN, 'color')
  end)

  spec.it('paints an image in its colors beside the gradient', function()
    local pixels = graphics_pixel_encoder.encode_rgba(
      { width = 3, height = 1, values = { 1, 1, 0 } },
      3,
      3,
      1,
      WHITE_GRADIENT,
      nil,
      { [2] = RED, [3] = GREEN }
    )
    expect.equal(
      pixels,
      '\255\255\255\255' .. RED .. '\255' .. '\0\0\0\0',
      'text, image and a transparent pixel'
    )
  end)

  spec.it('adds the colors of an image to the sixel palette', function()
    local sixel = graphics_sixel_builder.build(
      { width = 4, height = 1, values = { 1, 1, 1, 1 } },
      4,
      4,
      1,
      WHITE_GRADIENT,
      '#000000',
      {
        coverage = { width = 4, height = 1, values = { 0, 1, 0, 0 } },
        color = '#0000ff',
      },
      { [3] = RED, [4] = GREEN }
    )
    for name, color in pairs {
      text = '100;100;100',
      link = '0;0;100',
      ['red pixel'] = '100;0;0',
      ['green pixel'] = '0;100;0',
    } do
      expect.matches(sixel, '#%d+;2;' .. color, name)
    end
  end)

  spec.it('never runs out of sixel registers', function()
    local values, picture_colors = {}, {}
    local count = graphics_sixel_builder.MAX_PICTURE_COLORS + 10
    for index = 1, count do
      values[index] = 1
      picture_colors[index] = string.char(index, 0, 0)
    end
    local sixel = graphics_sixel_builder.build(
      { width = count, height = 1, values = values },
      count,
      count,
      1,
      WHITE_GRADIENT,
      '#000000',
      {
        coverage = { width = count, height = 1, values = {} },
        color = '#0000ff',
      },
      picture_colors
    )
    local highest = 0
    for register in sixel:gmatch '#(%d+);2;%d+;%d+;%d+' do
      if register ~= '255' then
        highest = math.max(highest, tonumber(register))
      end
    end
    expect.truthy(highest < 255, 'below the background register')
  end)
end)
