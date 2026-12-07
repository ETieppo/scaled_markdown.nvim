local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local view_row_step = require 'scaled_markdown.core.window.view_row_step'

local LINE_COUNT = 30
local PICTURE_LINE = 5

---@param filler_rows integer
---@param hidden_line? integer
local function show_picture_rows(filler_rows, hidden_line)
  ---@type string[]
  local lines = {}
  for index = 1, LINE_COUNT do
    lines[index] = 'line ' .. index
  end
  local buf = buffer_factory.from_lines(lines)
  local namespace_id = vim.api.nvim_create_namespace ''
  ---@type [string, string][][]
  local virt_lines = {}
  for index = 1, filler_rows do
    virt_lines[index] = { { '', 'Normal' } }
  end
  vim.api.nvim_buf_set_extmark(
    buf,
    namespace_id,
    PICTURE_LINE - 1,
    0,
    { virt_lines = virt_lines }
  )
  if hidden_line then
    vim.wo.conceallevel = 2
    vim.api.nvim_buf_set_extmark(
      buf,
      namespace_id,
      hidden_line - 1,
      0,
      { conceal_lines = '' }
    )
  end
end

---@param step fun(view: ViewTopProps): ViewTopProps?
---@param view ViewTopProps
---@param count integer
---@return ViewTopProps[]
local function walk(step, view, count)
  ---@type ViewTopProps[]
  local tops = {}
  for index = 1, count do
    view = step(view) --[[@as ViewTopProps]]
    tops[index] = view
  end
  return tops
end

spec.describe('view_row_step', function()
  spec.before_each(
    function() plugin_session.start { renderer = 'plain', enabled = false } end
  )

  spec.it('passes the rows of a picture one at a time', function()
    show_picture_rows(2)
    expect.deep_equal(
      walk(view_row_step.down, { topline = 5, topfill = 0 }, 4),
      {
        { topline = 6, topfill = 2 },
        { topline = 6, topfill = 1 },
        { topline = 6, topfill = 0 },
        { topline = 7, topfill = 0 },
      },
      'down'
    )
    expect.deep_equal(walk(view_row_step.up, { topline = 7, topfill = 0 }, 4), {
      { topline = 6, topfill = 0 },
      { topline = 6, topfill = 1 },
      { topline = 6, topfill = 2 },
      { topline = 5, topfill = 0 },
    }, 'up')
  end)

  spec.it('never stops on a hidden line', function()
    show_picture_rows(2, PICTURE_LINE + 1)
    expect.deep_equal(
      walk(view_row_step.down, { topline = 5, topfill = 0 }, 3),
      {
        { topline = 6, topfill = 2 },
        { topline = 6, topfill = 1 },
        { topline = 7, topfill = 0 },
      },
      'down'
    )
    expect.deep_equal(walk(view_row_step.up, { topline = 7, topfill = 0 }, 3), {
      { topline = 6, topfill = 1 },
      { topline = 6, topfill = 2 },
      { topline = 5, topfill = 0 },
    }, 'up')
  end)

  spec.it('stops at both ends of the buffer', function()
    show_picture_rows(2)
    expect.equal(view_row_step.up { topline = 1, topfill = 0 }, nil, 'top')
    expect.equal(
      view_row_step.down { topline = LINE_COUNT, topfill = 0 },
      nil,
      'bottom'
    )
  end)
end)
