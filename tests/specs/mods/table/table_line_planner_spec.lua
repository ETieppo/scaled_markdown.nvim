local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local table_line_planner =
  require 'scaled_markdown.mods.table.table_line_planner'

---@class TableEntryFlagsProps
---@field is_wide? boolean
---@field is_revealed? boolean

---@param name string
---@return TableVirtualLineProps
local function build_line(name) return { { name, '' } } end

local TOP_LINE = build_line 'top'
local BOTTOM_LINE = build_line 'bottom'

---@param row integer
---@param line_names string[]
---@param flags? TableEntryFlagsProps
---@return TableRowEntryProps
local function build_entry(row, line_names, flags)
  local entry_flags = flags or {}
  return {
    row = row,
    lines = vim.tbl_map(build_line, line_names),
    is_wide = entry_flags.is_wide == true,
    is_revealed = entry_flags.is_revealed == true,
  }
end

---@param lines TableVirtualLineProps[]
---@return string[]
local function line_names(lines)
  return vim.tbl_map(
    ---@param virtual_line TableVirtualLineProps
    ---@return string
    function(virtual_line) return virtual_line[1][1] end,
    lines
  )
end

---@param entries TableRowEntryProps[]
---@param preceding_row? integer
---@param following_row? integer
---@param is_following_row_blank? boolean
---@return TableLinePlanProps
local function plan_table(
  entries,
  preceding_row,
  following_row,
  is_following_row_blank
)
  return table_line_planner.plan(
    TOP_LINE,
    entries,
    BOTTOM_LINE,
    preceding_row,
    following_row,
    is_following_row_blank
  ) --[[@as TableLinePlanProps]]
end

spec.describe('table_line_planner', function()
  spec.it('overlays fitting rows between the borders', function()
    local plan_dto = plan_table {
      build_entry(0, { 'a1', 'a2' }),
      build_entry(1, { 'b1' }),
    }
    expect.equal(#plan_dto.anchors, 2, 'anchors')
    expect.deep_equal(
      line_names(plan_dto.anchors[1].lines_above),
      { 'top' },
      'top border'
    )
    expect.deep_equal(
      line_names(plan_dto.anchors[1].lines_below),
      { 'a2' },
      'continuation'
    )
    expect.deep_equal(
      line_names(plan_dto.anchors[2].lines_below),
      { 'bottom' },
      'bottom border'
    )
    expect.deep_equal(plan_dto.concealed_rows, {}, 'nothing concealed')
  end)

  spec.it('conceals wide rows and draws them below the row before', function()
    local plan_dto = plan_table {
      build_entry(0, { 'a1' }),
      build_entry(1, { 'w1', 'w2' }, { is_wide = true }),
    }
    expect.deep_equal(plan_dto.concealed_rows, { 1 }, 'concealed')
    expect.deep_equal(
      line_names(plan_dto.anchors[1].lines_below),
      { 'w1', 'w2', 'bottom' },
      'in order'
    )
  end)

  spec.it('draws wide rows above the fitting row after them', function()
    local plan_dto = plan_table {
      build_entry(0, { 'a1', 'a2' }),
      build_entry(1, { 'w1', 'w2' }, { is_wide = true }),
      build_entry(2, { 'b1' }),
    }
    expect.deep_equal(plan_dto.concealed_rows, { 1 }, 'concealed')
    expect.deep_equal(
      line_names(plan_dto.anchors[1].lines_below),
      {},
      'nothing before the concealed row'
    )
    expect.deep_equal(
      line_names(plan_dto.anchors[2].lines_above),
      { 'a2', 'w1', 'w2' },
      'in order'
    )
  end)

  spec.it(
    'draws trailing wide rows above a blank row after the table',
    function()
      local plan_dto = plan_table({
        build_entry(0, { 'a1' }),
        build_entry(1, { 'w1' }, { is_wide = true }),
      }, nil, 2, true)
      expect.deep_equal(
        line_names(plan_dto.anchors[1].lines_below),
        {},
        'nothing before the concealed row'
      )
      expect.equal(plan_dto.anchors[2].row, 2, 'following row')
      expect.deep_equal(
        line_names(plan_dto.anchors[2].lines_above),
        { 'w1', 'bottom' },
        'in order'
      )
    end
  )

  spec.it(
    'keeps trailing wide rows off a row of text after the table',
    function()
      local plan_dto = plan_table({
        build_entry(0, { 'a1' }),
        build_entry(1, { 'w1' }, { is_wide = true }),
      }, nil, 2, false)
      expect.equal(#plan_dto.anchors, 1, 'anchors')
      expect.deep_equal(
        line_names(plan_dto.anchors[1].lines_below),
        { 'w1', 'bottom' },
        'below the row before'
      )
    end
  )

  spec.it(
    'keeps wide rows before a revealed row below the row before',
    function()
      local plan_dto = plan_table {
        build_entry(0, { 'a1' }),
        build_entry(1, { 'w1' }, { is_wide = true }),
        build_entry(2, { 'r1' }, { is_revealed = true }),
        build_entry(3, { 'b1' }),
      }
      expect.deep_equal(
        line_names(plan_dto.anchors[1].lines_below),
        { 'w1' },
        'before the revealed row'
      )
      expect.deep_equal(
        line_names(plan_dto.anchors[2].lines_above),
        {},
        'nothing after the revealed row'
      )
    end
  )

  spec.it('draws leading wide rows above the first fitting row', function()
    local plan_dto = plan_table {
      build_entry(0, { 'w1' }, { is_wide = true }),
      build_entry(1, { 'a1' }),
    }
    expect.equal(plan_dto.anchors[1].row, 1, 'anchor')
    expect.deep_equal(
      line_names(plan_dto.anchors[1].lines_above),
      { 'top', 'w1' },
      'above'
    )
  end)

  spec.it('places lines after a revealed row above the next row', function()
    local plan_dto = plan_table {
      build_entry(0, { 'a1' }),
      build_entry(1, { 'r1' }, { is_revealed = true }),
      build_entry(2, { 'w1' }, { is_wide = true }),
      build_entry(3, { 'b1' }),
    }
    expect.deep_equal(
      line_names(plan_dto.anchors[1].lines_below),
      {},
      'nothing before the revealed row'
    )
    expect.deep_equal(
      line_names(plan_dto.anchors[2].lines_above),
      { 'w1' },
      'after the revealed row'
    )
  end)

  spec.it('draws the top border below the row before the table', function()
    local plan_dto = plan_table({
      build_entry(5, { 'r1' }, { is_revealed = true }),
      build_entry(6, { 'a1' }),
    }, 4)
    expect.equal(plan_dto.anchors[1].row, 4, 'preceding row')
    expect.deep_equal(
      line_names(plan_dto.anchors[1].lines_below),
      { 'top' },
      'top border'
    )
  end)

  spec.it('anchors to the row after the table when no row can', function()
    ---@type TableRowEntryProps[]
    local entries = { build_entry(0, { 'w1' }, { is_wide = true }) }
    expect.is_nil(
      table_line_planner.plan(TOP_LINE, entries, BOTTOM_LINE),
      'no anchor'
    )
    local plan_dto = plan_table(entries, nil, 1)
    expect.equal(plan_dto.anchors[1].row, 1, 'following row')
    expect.deep_equal(
      line_names(plan_dto.anchors[1].lines_above),
      { 'top', 'w1', 'bottom' },
      'whole table'
    )
  end)
end)
