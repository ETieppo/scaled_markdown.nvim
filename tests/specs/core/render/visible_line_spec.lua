local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local visible_line = require 'scaled_markdown.core.render.visible_line'

local ROW = 3

---@param col integer
---@param options vim.api.keyset.set_extmark
---@param row? integer
---@return ExtmarkBatchEntryProps
local function entry(col, options, row)
  return { row = row or ROW, col = col, options = options, key = '' }
end

---@param line string
---@param entries ExtmarkBatchEntryProps[]
---@return VisibleLineProps?
local function read(line, entries) return visible_line.read(line, ROW, entries) end

spec.describe('visible_line', function()
  spec.it(
    'reads a line without extmarks as it is',
    function()
      expect.deep_equal(
        read('  two words ', {}),
        { text = '  two words', start_col = 2, end_col = 11 },
        'line'
      )
    end
  )

  spec.it('leaves out concealed text', function()
    local entries = {
      entry(0, { end_row = ROW, end_col = 3, conceal = '' }),
      entry(5, { end_row = ROW, end_col = 9, conceal = '' }),
    }
    expect.deep_equal(
      read('<b>hi</b>', entries),
      { text = 'hi', start_col = 3, end_col = 5 },
      'line'
    )
  end)

  spec.it('leaves out text concealed from a row above', function()
    local entries = {
      entry(0, { end_row = ROW, end_col = 2, conceal = '' }, ROW - 1),
    }
    local visible = read('">text', entries)
    expect.equal(visible and visible.text, 'text', 'text')
  end)

  spec.it('adds inline icons', function()
    local entries = {
      entry(0, { virt_text = { { '* ', 'A' } }, virt_text_pos = 'inline' }),
    }
    local visible = read('link', entries)
    expect.equal(visible and visible.text, '* link', 'text')
    expect.equal(visible and visible.start_col, 0, 'start')
  end)

  spec.it('finds a line that shows only an icon', function()
    local entries = {
      entry(0, { end_row = ROW, end_col = 5, conceal = '' }),
      entry(0, { virt_text = { { 'cat', 'A' } }, virt_text_pos = 'inline' }),
    }
    expect.deep_equal(
      read('<img>', entries),
      { text = 'cat', start_col = 0, end_col = 0 },
      'line'
    )
  end)

  spec.it('skips a line that is covered, hidden or blank', function()
    local overlay = { virt_text = { { 'x', 'A' } }, virt_text_pos = 'overlay' }
    expect.equal(read('text', { entry(0, overlay) }), nil, 'covered')
    expect.equal(
      read('text', { entry(0, { conceal_lines = '' }) }),
      nil,
      'hidden'
    )
    expect.equal(read('  ', {}), nil, 'blank')
  end)
end)
