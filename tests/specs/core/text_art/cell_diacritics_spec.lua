local CELL_DIACRITICS = require 'scaled_markdown.core.text_art.cell_diacritics'
local expect = require 'harness.assertions'
local graphics_placeholder_builder =
  require 'scaled_markdown.core.text_art.graphics_placeholder_builder'
local spec = require 'harness.spec'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local KITTY_DIACRITIC_COUNT = 297
local TALL_ROWS = 60
local COLUMNS = 3

spec.describe('cell diacritics', function()
  spec.it('has every mark of the kitty protocol, each one once', function()
    ---@type table<string, boolean>
    local is_seen = {}
    for _, diacritic in ipairs(CELL_DIACRITICS) do
      expect.falsy(is_seen[diacritic], 'unique')
      is_seen[diacritic] = true
    end
    expect.equal(#CELL_DIACRITICS, KITTY_DIACRITIC_COUNT, 'count')
    expect.equal(vim.fn.char2nr(CELL_DIACRITICS[1]), 0x0305, 'first')
    expect.equal(
      vim.fn.char2nr(CELL_DIACRITICS[KITTY_DIACRITIC_COUNT]),
      0x1D244,
      'last'
    )
  end)

  spec.it('names the row and the column in each cell', function()
    local lines = graphics_placeholder_builder.build_lines(COLUMNS, TALL_ROWS)
    expect.equal(#lines, TALL_ROWS, 'rows')
    local cells = utf8_text.split_characters(lines[TALL_ROWS])
    expect.equal(#cells, COLUMNS, 'a cell is one character')
    expect.truthy(
      vim.endswith(cells[2], CELL_DIACRITICS[TALL_ROWS] .. CELL_DIACRITICS[2]),
      'row, then column'
    )
  end)

  spec.it('tells picture cells from text', function()
    local line = graphics_placeholder_builder.build_lines(1, 1)[1]
    expect.truthy(graphics_placeholder_builder.is_placeholder(line), 'picture')
    expect.falsy(graphics_placeholder_builder.is_placeholder 'a', 'text')
  end)
end)
