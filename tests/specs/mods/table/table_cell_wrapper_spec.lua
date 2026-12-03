local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local table_cell_parser = require 'scaled_markdown.mods.table.table_cell_parser'
local table_cell_wrapper =
  require 'scaled_markdown.mods.table.table_cell_wrapper'

spec.describe('table_cell_wrapper', function()
  spec.it('keeps a cell that fits as a single line', function()
    local cell_dto = table_cell_parser.parse 'short'
    expect.deep_equal(
      table_cell_wrapper.wrap(cell_dto, 10),
      { cell_dto },
      'unchanged'
    )
  end)

  spec.it(
    'wraps words and keeps inline code across lines',
    function()
      expect.deep_equal(
        table_cell_wrapper.wrap(
          table_cell_parser.parse 'call `foo bar` then',
          8
        ),
        {
          {
            text = 'call foo',
            segments = {
              { text = 'call ', is_code = false },
              { text = 'foo', is_code = true },
            },
          },
          {
            text = 'bar then',
            segments = {
              { text = 'bar', is_code = true },
              { text = ' then', is_code = false },
            },
          },
        },
        'wrapped lines'
      )
    end
  )

  spec.it('splits words wider than the column', function()
    expect.deep_equal(
      vim.tbl_map(
        ---@param line_dto TableCellProps
        ---@return string
        function(line_dto) return line_dto.text end,
        table_cell_wrapper.wrap(table_cell_parser.parse 'abcdefghij', 4)
      ),
      { 'abcd', 'efgh', 'ij' },
      'pieces'
    )
  end)
end)
