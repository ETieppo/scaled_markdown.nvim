local expect = require 'harness.assertions'
local picture_slices = require 'scaled_markdown.core.image.picture_slices'
local spec = require 'harness.spec'

---@type CellSizeProps
local CELL_SIZE = { width = 10, height = 20 }
local MAX_ROWS = 50

---@param first_row integer
---@param last_row integer
---@return integer[]
local function rows_between(first_row, last_row)
  ---@type integer[]
  local rows = {}
  for row = first_row, last_row do
    rows[#rows + 1] = row
  end
  return rows
end

---@param overrides? table<string, any>
---@return PictureSliceProps[]?
local function plan(overrides)
  return picture_slices.plan(vim.tbl_extend('force', {
    picture_width = 600,
    picture_height = 4000,
    columns = 30,
    cell_size = CELL_SIZE,
    max_rows = MAX_ROWS,
    first_row = 10,
    anchor_rows = rows_between(10, 29),
  }, overrides or {}))
end

spec.describe('picture_slices', function()
  spec.it(
    'leaves a picture that fits the window in one piece',
    function() expect.is_nil(plan { picture_height = 2000 }, 'fifty rows') end
  )

  spec.it('cuts a taller picture into slices of equal height', function()
    local slices = plan() --[[@as PictureSliceProps[] ]]
    expect.equal(#slices, 7, 'slices')
    local next_top_row = 0
    for index, slice in ipairs(slices) do
      expect.equal(slice.slice.top_row, next_top_row, 'top of ' .. index)
      next_top_row = next_top_row + slice.slice.rows
    end
    expect.equal(next_top_row, 100, 'rows covered')
    expect.equal(slices[1].slice.rows, 15, 'first slice')
    expect.equal(slices[7].slice.rows, 10, 'last slice')
  end)

  spec.it('hangs the slices off the last rows of the block', function()
    local slices = plan() --[[@as PictureSliceProps[] ]]
    expect.equal(slices[1].first_row, 10, 'first slice starts the block')
    expect.equal(slices[1].last_row, 23, 'first anchor')
    for index = 2, #slices do
      expect.equal(slices[index].first_row, 22 + index, 'start of ' .. index)
      expect.equal(slices[index].last_row, 22 + index, 'anchor of ' .. index)
    end
  end)

  spec.it('hides the rows between two anchors with the later slice', function()
    local slices = plan { anchor_rows = { 10, 11, 12, 14, 20, 25, 27, 29 } } --[[@as PictureSliceProps[] ]]
    expect.equal(#slices, 7, 'slices')
    expect.equal(slices[1].last_row, 11, 'first anchor')
    expect.equal(slices[3].first_row, 13, 'third slice starts after 12')
    expect.equal(slices[3].last_row, 14, 'third anchor')
    expect.equal(slices[7].last_row, 29, 'last anchor')
  end)

  spec.it('makes slices taller when the block has few rows', function()
    local slices = plan { anchor_rows = { 27, 28, 29 } } --[[@as PictureSliceProps[] ]]
    expect.equal(#slices, 3, 'slices')
    expect.equal(slices[1].slice.rows, 34, 'rows')
    expect.equal(slices[1].first_row, 10, 'first slice starts the block')
  end)

  spec.it('keeps one piece when the rows cannot hold the slices', function()
    expect.is_nil(plan { anchor_rows = { 29 } }, 'one row')
    expect.is_nil(
      plan { picture_height = 8000, anchor_rows = { 27, 28, 29 } },
      'slices taller than the window'
    )
  end)

  spec.it('never makes a slice taller than a small window', function()
    local slices = plan { max_rows = 8 } --[[@as PictureSliceProps[] ]]
    expect.equal(#slices, 13, 'slices')
    expect.equal(slices[1].slice.rows, 8, 'rows')
  end)
end)
