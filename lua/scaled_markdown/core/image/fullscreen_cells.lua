local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local image_cells = require 'scaled_markdown.core.image.image_cells'

local NAMESPACE_NAME = 'scaled_markdown_fullscreen'

---@class fullscreen_cells
local fullscreen_cells = {}

local namespace_id = vim.api.nvim_create_namespace(NAMESPACE_NAME)

---@param buf integer
---@param art ImageArtProps
---@param top integer
---@param left integer
function fullscreen_cells.show(buf, art, top, left)
  vim.api.nvim_buf_clear_namespace(buf, namespace_id, 0, -1)
  if not art.lines then return end
  for row_index = 1, art.rows do
    vim.api.nvim_buf_set_extmark(buf, namespace_id, top + row_index - 1, 0, {
      virt_text = { { image_cells.read(art, row_index) } },
      virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.OVERLAY,
      virt_text_win_col = left,
      strict = false,
    })
  end
end

return fullscreen_cells
