local PATH_COMMAND_KIND_ENUM =
  require 'scaled_markdown.core.enums.path_command_kind_enum'
local expect = require 'harness.assertions'
local outline_flattener =
  require 'scaled_markdown.core.raster.outline_flattener'
local spec = require 'harness.spec'

---@type RasterTransformProps
local IDENTITY_TRANSFORM =
  { scale_x = 1, scale_y = 1, origin_x = 0, origin_y = 0 }
---@type GlyphOutlineProps
local SEGMENT_OUTLINE = {
  commands = {
    { kind = PATH_COMMAND_KIND_ENUM.MOVE, x = 0, y = 0 },
    { kind = PATH_COMMAND_KIND_ENUM.LINE, x = 1, y = 0 },
  },
}

---@return FontFaceProps, integer[]
local function build_face()
  ---@type integer[]
  local loaded_glyphs = {}
  local face = {
    ---@param glyph_index integer
    ---@return GlyphOutlineProps
    load_outline = function(glyph_index)
      loaded_glyphs[#loaded_glyphs + 1] = glyph_index
      return SEGMENT_OUTLINE
    end,
  }
  return face, --[[@as FontFaceProps]]
    loaded_glyphs
end

spec.describe('outline_flattener', function()
  spec.it('flattens every placed glyph at its own offset', function()
    local face, loaded_glyphs = build_face()
    ---@type number[][]
    local lines = {}
    outline_flattener.flatten_run(
      face,
      {
        { glyph_index = 7, x = 0 },
        { glyph_index = 9, x = 10 },
      },
      IDENTITY_TRANSFORM,
      function(start_x, start_y, end_x, end_y)
        lines[#lines + 1] = { start_x, start_y, end_x, end_y }
      end
    )
    expect.deep_equal(loaded_glyphs, { 7, 9 }, 'outlines loaded in order')
    expect.contains(lines, { 0, 0, 1, 0 }, 'first glyph segment')
    expect.contains(lines, { 10, 0, 11, 0 }, 'second glyph segment')
  end)

  spec.it('emits nothing for an empty run', function()
    local face, loaded_glyphs = build_face()
    local line_count = 0
    outline_flattener.flatten_run(
      face,
      {},
      IDENTITY_TRANSFORM,
      function() line_count = line_count + 1 end
    )
    expect.equal(#loaded_glyphs, 0, 'no outline loaded')
    expect.equal(line_count, 0, 'no line')
  end)
end)
