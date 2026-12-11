local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'

---@class inline_virtual_text
local inline_virtual_text = {}

---@param writer ExtmarkWriterProps
---@param row integer
---@param col integer
---@param text string
---@param highlight_group string
---@param priority? integer
function inline_virtual_text.add(
  writer,
  row,
  col,
  text,
  highlight_group,
  priority
)
  writer.set_extmark(row, col, {
    virt_text = { { text, highlight_group } },
    virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.INLINE,
    priority = priority,
  })
end

return inline_virtual_text
