local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local extmark_writer = require 'scaled_markdown.core.render.extmark_writer'
local latex_failed_source =
  require 'scaled_markdown.mods.latex.latex_failed_source'
local render_pipeline = require 'scaled_markdown.core.render.render_pipeline'
local spec = require 'harness.spec'

local ERROR_GROUP = 'ScaledMarkdownLatexError'
local EMPTY_ROW = 2
---@type string[]
local LINES = { 'see $$', '  x + 1', '', '$$ here' }

---@class HighlightedRangeProps
---@field row integer
---@field start_col integer
---@field end_row integer
---@field end_col integer

---@param row_slices LatexRowSliceProps[]
---@return integer
local function render(row_slices)
  local buf = buffer_factory.from_lines(LINES)
  latex_failed_source.render({
    is_display = true,
    is_standalone = true,
    source = 'x + 1',
    row_slices = row_slices,
    anchor_row = 0,
    anchor_col = 4,
  }, extmark_writer.new(buf, render_pipeline.namespace_id(), {}, 0))
  return buf
end

---@param buf integer
---@return HighlightedRangeProps[]
local function error_ranges(buf)
  return vim.tbl_map(
    ---@param entry ExtmarkEntryProps
    ---@return HighlightedRangeProps
    function(entry)
      return {
        row = entry.row,
        start_col = entry.col,
        end_row = entry.details.end_row,
        end_col = entry.details.end_col,
      }
    end,
    extmark_reader.find_all(buf, extmark_predicates.with_highlight(ERROR_GROUP))
  )
end

spec.describe('latex_failed_source', function()
  spec.it('highlights the columns of every row slice as an error', function()
    local buf = render {
      { row = 0, start_col = 4, end_col = 6 },
      { row = 1, start_col = 2, end_col = 7 },
      { row = 3, start_col = 0, end_col = 2 },
    }
    expect.deep_equal(error_ranges(buf), {
      { row = 0, start_col = 4, end_row = 0, end_col = 6 },
      { row = 1, start_col = 2, end_row = 1, end_col = 7 },
      { row = 3, start_col = 0, end_row = 3, end_col = 2 },
    }, 'error highlights')
    expect.equal(#extmark_reader.list(buf), 3, 'nothing else written')
  end)

  spec.it('leaves a row slice without text unhighlighted', function()
    local buf = render {
      { row = 1, start_col = 2, end_col = 7 },
      { row = EMPTY_ROW, start_col = 0, end_col = 0 },
      { row = 3, start_col = 0, end_col = 2 },
    }
    expect.deep_equal(extmark_reader.on_row(buf, EMPTY_ROW), {}, 'empty row')
    expect.deep_equal(error_ranges(buf), {
      { row = 1, start_col = 2, end_row = 1, end_col = 7 },
      { row = 3, start_col = 0, end_row = 3, end_col = 2 },
    }, 'error highlights')
  end)

  spec.it(
    'writes nothing for a block whose row slices are all empty',
    function()
      local buf = render {
        { row = 1, start_col = 3, end_col = 3 },
        { row = EMPTY_ROW, start_col = 0, end_col = 0 },
      }
      expect.deep_equal(extmark_reader.list(buf), {}, 'no extmarks')
    end
  )
end)
