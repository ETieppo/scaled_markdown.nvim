local expect = require 'harness.assertions'
local image_cells = require 'scaled_markdown.core.image.image_cells'
local spec = require 'harness.spec'

local HIGHLIGHT = 'PictureId'
---@type [string, string][]
local PREFIX = { { '> ', 'Quote' } }
---@type ImageArtProps
local PAINTED_ART = {
  positioned_image_id = 1,
  columns = 3,
  rows = 3,
  byte_count = 0,
  width = 30,
  height = 60,
}
---@type ImageArtProps
local WRITTEN_ART = vim.tbl_extend(
  'force',
  PAINTED_ART,
  { lines = { 'aaa', 'bbb', 'ccc' }, highlight = HIGHLIGHT }
)

---@param lines [string, string][][]
---@return string[]
local function texts(lines)
  return vim.tbl_map(
    ---@param line [string, string][]
    ---@return string
    function(line)
      return table.concat(
        vim.tbl_map(function(chunk) return chunk[1] end, line)
      )
    end,
    lines
  )
end

spec.describe('image_cells', function()
  spec.it('leaves blank cells under a picture painted over them', function()
    local text, highlight = image_cells.read(PAINTED_ART, 1)
    expect.equal(text, '   ', 'blank')
    expect.is_nil(highlight, 'no highlight of its own')
    expect.deep_equal(
      texts { image_cells.cover(PAINTED_ART, 1, 2, 8) },
      { (' '):rep(8) },
      'cover'
    )
    expect.deep_equal(
      image_cells.build_lines(PAINTED_ART, 2, PREFIX, 2),
      { PREFIX, PREFIX },
      'only the prefix'
    )
  end)

  spec.it('writes the row of a picture made of text', function()
    local text, highlight = image_cells.read(WRITTEN_ART, 2)
    expect.equal(text, 'bbb', 'row')
    expect.equal(highlight, HIGHLIGHT, 'highlight')
  end)

  spec.it('covers the source around a picture made of text', function()
    expect.deep_equal(
      texts { image_cells.cover(WRITTEN_ART, 1, 2, 8) },
      { '  aaa   ' },
      'both sides'
    )
    expect.deep_equal(
      texts { image_cells.cover(WRITTEN_ART, 1, 0, 3) },
      { 'aaa' },
      'exact fit'
    )
  end)

  spec.it('writes the remaining rows after their prefix', function()
    expect.deep_equal(
      texts(image_cells.build_lines(WRITTEN_ART, 2, PREFIX, 1)),
      { '>  bbb', '>  ccc' },
      'from the second row'
    )
    expect.equal(
      #image_cells.build_lines(WRITTEN_ART, 1, {}, 0),
      3,
      'from the first row'
    )
  end)
end)
