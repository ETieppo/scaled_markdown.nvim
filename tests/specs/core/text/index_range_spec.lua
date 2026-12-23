local expect = require 'harness.assertions'
local index_range = require 'scaled_markdown.core.text.index_range'
local spec = require 'harness.spec'

spec.describe('index_range', function()
  spec.it('contains both ends of each range and nothing between', function()
    ---@type TextIndexRangeProps[]
    local ranges =
      { { start_index = 2, end_index = 3 }, { start_index = 6, end_index = 6 } }
    ---@type integer[]
    local contained = {}
    for index = 1, 7 do
      if index_range.any_contains(ranges, index) then
        contained[#contained + 1] = index
      end
    end
    expect.deep_equal(contained, { 2, 3, 6 }, 'indexes')
    expect.falsy(index_range.any_contains({}, 1), 'no ranges')
  end)
end)
