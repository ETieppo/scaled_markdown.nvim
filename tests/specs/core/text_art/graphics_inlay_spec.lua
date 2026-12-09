local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local graphics_inlay = require 'scaled_markdown.core.text_art.graphics_inlay'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local text_line_layout = require 'scaled_markdown.core.layout.text_line_layout'

local SCALE = 0.5
local ADVANCE = 10
local KERNING = -3
local FONT_SIZE = 20
local PICTURE_WIDTH = 40
local PICTURE_HEIGHT = 10
---@type GraphicsInlayProps
local INLAY = {
  width = 2,
  coverage = '\0\0' .. '\255\0' .. '\0\255' .. '\0\0',
  baseline = 2,
  first_row = 1,
  last_row = 2,
}
---@type FontFaceProps
local FACE = {
  units_per_em = 100,
  ascender = 80,
  descender = -20,
  line_gap = 0,
  find_glyph_index = function(codepoint) return codepoint end,
  advance_width = function() return ADVANCE end,
  kerning = function() return KERNING end,
  load_outline = function() return { commands = { {} } } end,
}

spec.describe('graphics_inlay', function()
  spec.it('gives a picture its own width and no kerning', function()
    local face = graphics_inlay.extend_face(FACE, { INLAY }, SCALE)
    local layout =
      text_line_layout.layout(face, 'ab' .. graphics_inlay.character(1) .. 'c')
    local placements = layout.placements
    expect.equal(placements[2].x, ADVANCE + KERNING, 'letters are kerned')
    expect.equal(placements[3].x, placements[2].x + ADVANCE, 'picture')
    expect.equal(
      placements[4].x,
      placements[3].x + INLAY.width / SCALE,
      'after the picture'
    )
    expect.equal(
      #face.load_outline(placements[3].glyph_index).commands,
      0,
      'picture outline'
    )
    expect.equal(#face.load_outline(1).commands, 1, 'letter outline')
  end)

  spec.it('measures the ink around the baseline', function()
    local ascent, descent = graphics_inlay.measure { INLAY }
    expect.equal(ascent, 1, 'ascent')
    expect.equal(descent, 1, 'descent')
  end)

  spec.it('draws a picture on the baseline of its line', function()
    local face = graphics_inlay.extend_face(FACE, { INLAY }, SCALE)
    local layout = text_line_layout.layout(face, graphics_inlay.character(1))
    local bitmap = { width = 2, height = 3, values = { 0, 0, 0, 0, 0, 0 } }
    graphics_inlay.draw_line(bitmap, { INLAY }, layout.placements, SCALE, 2)
    expect.deep_equal(bitmap.values, { 0, 0, 1, 0, 0, 1 }, 'values')
  end)

  spec.it('leaves out a picture wider than the room for the text', function()
    local path = vim.fn.tempname() .. '.png'
    generated_cache_folder.write_png(path, PICTURE_WIDTH, PICTURE_HEIGHT)
    stub.replace(
      process_runner,
      'run_sync',
      function()
        return {
          code = 0,
          stdout = ('\255'):rep(PICTURE_WIDTH * PICTURE_HEIGHT),
        }
      end
    )
    local inlays = graphics_inlay.load_all({ path }, FONT_SIZE, PICTURE_WIDTH)
    expect.equal(inlays and inlays[1].width, PICTURE_WIDTH, 'fits')
    expect.is_nil(
      graphics_inlay.load_all({ path }, FONT_SIZE, PICTURE_WIDTH - 1),
      'too wide'
    )
  end)
end)
