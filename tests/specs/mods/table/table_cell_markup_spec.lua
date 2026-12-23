local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local table_cell_builder =
  require 'scaled_markdown.mods.table.table_cell_builder'
local table_cell_parser = require 'scaled_markdown.mods.table.table_cell_parser'
local table_cell_wrapper =
  require 'scaled_markdown.mods.table.table_cell_wrapper'

---@param source_text string
---@param styles InlineStyleProps[]
---@param spans? InlineSpanProps[]
---@return TableCellDto
local function build_cell(source_text, styles, spans)
  return table_cell_builder.new(
    { buf = 0, inline_spans = function() return spans or {} end },
    function() return { max_columns = 20, max_rows = 6 } end,
    function() return styles end
  )(source_text)
end

spec.describe('markup in a table cell', function()
  spec.it('drops delimiters, link destinations and escapes', function()
    ---@type table<string, string>
    local shown_by_source = {
      ['**a** *b* ~~c~~'] = 'a b c',
      ['[a](https://example.com)'] = 'a',
      ['**[a](https://example.com)**'] = 'a',
      ['[a][ref]'] = 'a',
      ['<https://example.com>'] = 'https://example.com',
      [ [[\*a\*]] ] = '*a*',
      ['2 * 3, a_b_c and [WIP]'] = '2 * 3, a_b_c and [WIP]',
      ['**漢字** é'] = '漢字 é',
    }
    for source, shown in pairs(shown_by_source) do
      expect.equal(table_cell_parser.parse(source).text, shown, source)
    end
  end)

  spec.it('keeps markup inside code and escaped backticks', function()
    expect.deep_equal(table_cell_parser.parse '`**a**`', {
      text = '**a**',
      segments = { { text = '**a**', is_code = true } },
    }, 'code')
    expect.deep_equal(table_cell_parser.parse [[\`a\`]], {
      text = '`a`',
      segments = { { text = '`a`', is_code = false } },
    }, 'escaped')
  end)

  spec.it(
    'keeps the source of an image no mod draws',
    function()
      expect.equal(
        table_cell_parser.parse('**a** ![*b*](c.png)').text,
        'a ![*b*](c.png)',
        'image'
      )
    end
  )

  spec.it(
    'reads an escaped pipe as a pipe',
    function()
      expect.equal(build_cell([[a \| **b**]], {}).text, 'a | b', 'text')
    end
  )

  spec.it(
    'stacks the styles around each character',
    function()
      expect.deep_equal(
        build_cell('**a [b](u)** c', {
          { start_index = 1, end_index = 12, highlight = 'Strong' },
          { start_index = 6, end_index = 6, highlight = 'Link' },
        }),
        {
          text = 'a b c',
          segments = {
            { text = 'a ', is_code = false, styles = { 'Strong' } },
            { text = 'b', is_code = false, styles = { 'Strong', 'Link' } },
            { text = ' c', is_code = false },
          },
        },
        'cell'
      )
    end
  )

  spec.it(
    'gives a span the styles around it',
    function()
      expect.deep_equal(
        build_cell(
          '**`k`**',
          { { start_index = 1, end_index = 7, highlight = 'Strong' } },
          {
            {
              start_index = 3,
              end_index = 5,
              text = 'k',
              chunks = { { 'k', 'Code' } },
            },
          }
        ).segments,
        {
          {
            text = 'k',
            is_code = false,
            highlight = 'Code',
            styles = { 'Strong' },
          },
        },
        'segments'
      )
    end
  )

  spec.it('keeps the styles of a cell that wraps', function()
    local cell_dto = build_cell(
      '**one two** six',
      { { start_index = 1, end_index = 11, highlight = 'Strong' } }
    )
    expect.deep_equal(table_cell_wrapper.wrap(cell_dto, 7), {
      {
        text = 'one two',
        segments = {
          { text = 'one two', is_code = false, styles = { 'Strong' } },
        },
      },
      { text = 'six', segments = { { text = 'six', is_code = false } } },
    }, 'lines')
  end)
end)
