local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local fullscreen_cells = require 'scaled_markdown.core.image.fullscreen_cells'
local spec = require 'harness.spec'

local TOP = 1
local LEFT = 4
---@type ImageArtProps
local PAINTED_ART = {
  positioned_image_id = 1,
  columns = 3,
  rows = 2,
  byte_count = 0,
  width = 30,
  height = 40,
}
---@type ImageArtProps
local WRITTEN_ART = vim.tbl_extend(
  'force',
  PAINTED_ART,
  { lines = { 'aaa', 'bbb' }, highlight = 'PictureId' }
)

---@param buf integer
---@return [integer, string, integer][]
local function shown(buf)
  return vim.tbl_map(
    ---@param extmark vim.api.keyset.get_extmark_item
    ---@return [integer, string, integer]
    function(extmark)
      local details = extmark[4] or {}
      return {
        extmark[2],
        details.virt_text[1][1],
        details.virt_text_win_col,
      }
    end,
    vim.api.nvim_buf_get_extmarks(buf, -1, 0, -1, { details = true })
  )
end

spec.describe('fullscreen_cells', function()
  spec.it('writes a picture made of text where it is centered', function()
    local buf = buffer_factory.from_lines { '', '', '', '' }
    fullscreen_cells.show(buf, WRITTEN_ART, TOP, LEFT)
    expect.deep_equal(
      shown(buf),
      { { TOP, 'aaa', LEFT }, { TOP + 1, 'bbb', LEFT } },
      'rows'
    )
    fullscreen_cells.show(buf, WRITTEN_ART, 0, 0)
    expect.equal(#shown(buf), 2, 'replaced by the next one')
  end)

  spec.it('writes nothing for a picture painted on the screen', function()
    local buf = buffer_factory.from_lines { '', '', '', '' }
    fullscreen_cells.show(buf, WRITTEN_ART, TOP, LEFT)
    fullscreen_cells.show(buf, PAINTED_ART, TOP, LEFT)
    expect.deep_equal(shown(buf), {}, 'cleared')
  end)
end)
