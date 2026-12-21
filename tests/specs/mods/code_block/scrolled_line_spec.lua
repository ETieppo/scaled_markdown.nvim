local expect = require 'harness.assertions'
local scrolled_line = require 'scaled_markdown.mods.code_block.scrolled_line'
local spec = require 'harness.spec'

local TABSTOP = 4

---@param text string
---@param clip CodeBlockLineClipProps
---@return string
local function shown_text(text, clip)
  ---@type table<integer, boolean>
  local is_hidden = {}
  for _, range in ipairs(clip.hidden_ranges) do
    for col = range.start_col, range.end_col - 1 do
      is_hidden[col] = true
    end
  end
  ---@type table<integer, integer>
  local padding_by_col = {}
  for _, padding in ipairs(clip.paddings) do
    padding_by_col[padding.col] = padding.width
  end
  ---@type string[]
  local shown = {}
  for col = 0, #text - 1 do
    if padding_by_col[col] then
      shown[#shown + 1] = (' '):rep(padding_by_col[col])
    end
    if not is_hidden[col] then
      shown[#shown + 1] = text:sub(col + 1, col + 1)
    end
  end
  return table.concat(shown)
end

spec.describe('code_block scrolled_line', function()
  spec.it('measures tabs to the next tab stop', function()
    expect.equal(scrolled_line.measure('ab', TABSTOP), 2, 'plain')
    expect.equal(scrolled_line.measure('a\tb', TABSTOP), 5, 'tab')
    expect.equal(scrolled_line.measure('日本', TABSTOP), 4, 'wide')
  end)

  spec.it('hides nothing on a line that fits from the start', function()
    local clip = scrolled_line.clip('short', 0, 10, TABSTOP)
    expect.deep_equal(clip.hidden_ranges, {}, 'hidden')
    expect.deep_equal(clip.paddings, {}, 'paddings')
  end)

  spec.it('shows the columns from the offset for the width', function()
    local text = 'abcdefghijklmnop'
    local clip = scrolled_line.clip(text, 3, 5, TABSTOP)
    expect.equal(shown_text(text, clip), 'defgh', 'shown')
    expect.deep_equal(clip.hidden_ranges, {
      { start_col = 0, end_col = 3 },
      { start_col = 8, end_col = 16 },
    }, 'one range on each side')
  end)

  spec.it('hides a line shorter than the offset', function()
    local text = 'abc'
    expect.equal(
      shown_text(text, scrolled_line.clip(text, 5, 4, TABSTOP)),
      '',
      'shown'
    )
  end)

  spec.it('draws a tab as the spaces it takes', function()
    local text = 'a\tb'
    expect.equal(
      shown_text(text, scrolled_line.clip(text, 0, 10, TABSTOP)),
      'a   b',
      'whole tab'
    )
    expect.equal(
      shown_text(text, scrolled_line.clip(text, 2, 10, TABSTOP)),
      '  b',
      'tab cut by the offset'
    )
  end)

  spec.it('keeps the columns of a wide character cut by an edge', function()
    local text = 'a日b'
    expect.equal(
      shown_text(text, scrolled_line.clip(text, 2, 5, TABSTOP)),
      ' b',
      'cut on the left'
    )
    expect.equal(
      shown_text(text, scrolled_line.clip(text, 0, 2, TABSTOP)),
      'a ',
      'cut on the right'
    )
  end)
end)
