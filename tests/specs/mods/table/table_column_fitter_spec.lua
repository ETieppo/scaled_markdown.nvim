local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local table_column_fitter =
  require 'scaled_markdown.mods.table.table_column_fitter'

local CELL_PADDING = 1
local MIN_COLUMN_WIDTH = 3

spec.describe('table_column_fitter', function()
  spec.it(
    'keeps the natural widths when the table fits',
    function()
      expect.deep_equal(
        table_column_fitter.fit({ 5, 5, 5 }, CELL_PADDING, MIN_COLUMN_WIDTH, 40),
        { 5, 5, 5 },
        'natural'
      )
    end
  )

  spec.it(
    'shrinks the widest columns first',
    function()
      expect.deep_equal(
        table_column_fitter.fit(
          { 5, 60, 10 },
          CELL_PADDING,
          MIN_COLUMN_WIDTH,
          40
        ),
        { 5, 15, 10 },
        'widest shrunk'
      )
    end
  )

  spec.it(
    'spreads the spare width over the shrunk columns',
    function()
      expect.deep_equal(
        table_column_fitter.fit(
          { 20, 20, 20 },
          CELL_PADDING,
          MIN_COLUMN_WIDTH,
          41
        ),
        { 11, 10, 10 },
        'whole budget used'
      )
    end
  )

  spec.it(
    'gives up when the minimum widths do not fit',
    function()
      expect.is_nil(
        table_column_fitter.fit(
          { 5, 60, 10 },
          CELL_PADDING,
          MIN_COLUMN_WIDTH,
          10
        ),
        'too narrow'
      )
    end
  )
end)
