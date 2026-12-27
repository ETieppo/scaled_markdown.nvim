local expect = require 'harness.assertions'
local frame_splitter = require 'scaled_markdown.core.image.frame_splitter'
local spec = require 'harness.spec'

local END_MARKER = '\255\217'
local FIRST = 'first' .. END_MARKER
local SECOND = 'second' .. END_MARKER

spec.describe('frame_splitter', function()
  spec.it('splits frames wherever the data is cut', function()
    local data = FIRST .. SECOND
    for size = 1, #data do
      local splitter = frame_splitter.new(END_MARKER)
      ---@type string[]
      local frames = {}
      for start = 1, #data, size do
        vim.list_extend(
          frames,
          splitter.push(data:sub(start, start + size - 1))
        )
      end
      expect.deep_equal(frames, { FIRST, SECOND }, 'cut every ' .. size)
    end
  end)

  spec.it('keeps back a frame that is not complete', function()
    local splitter = frame_splitter.new(END_MARKER)
    expect.deep_equal(splitter.push(FIRST .. 'sec'), { FIRST }, 'complete')
    expect.deep_equal(splitter.push('ond' .. END_MARKER), { SECOND }, 'rest')
  end)
end)
