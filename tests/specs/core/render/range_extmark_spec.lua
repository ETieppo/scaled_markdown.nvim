local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local expect = require 'harness.assertions'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local spec = require 'harness.spec'

local HIGHLIGHT_GROUP = 'Title'

---@class RecordedExtmarkProps
---@field row integer
---@field col integer
---@field options vim.api.keyset.set_extmark

---@return ExtmarkWriterProps, RecordedExtmarkProps[]
local function build_recording_writer()
  ---@type RecordedExtmarkProps[]
  local recorded = {}
  ---@type ExtmarkWriterProps
  local writer = {
    set_extmark = function(row, col, options)
      recorded[#recorded + 1] = { row = row, col = col, options = options }
      return #recorded
    end,
  }
  return writer, recorded
end

spec.describe('range extmarks', function()
  spec.it('conceals a range with empty text', function()
    local writer, recorded = build_recording_writer()
    concealed_range.hide(writer, 1, 2, 3, 4)
    expect.deep_equal(recorded, {
      {
        row = 1,
        col = 2,
        options = { end_row = 3, end_col = 4, conceal = '' },
      },
    }, 'concealed')
  end)

  spec.it('highlights a range with a group', function()
    local writer, recorded = build_recording_writer()
    highlighted_range.apply(writer, 0, 1, 0, 5, HIGHLIGHT_GROUP)
    expect.deep_equal(recorded, {
      {
        row = 0,
        col = 1,
        options = { end_row = 0, end_col = 5, hl_group = HIGHLIGHT_GROUP },
      },
    }, 'highlighted')
  end)
end)
