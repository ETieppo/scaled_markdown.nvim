local INLINE_POSITION = 'inline'

---@class inline_virtual_text
local inline_virtual_text = {}

---@param writer ExtmarkWriterProps
---@param row integer
---@param col integer
---@param text string
---@param highlight_group string
function inline_virtual_text.add(writer, row, col, text, highlight_group)
  writer.set_extmark(row, col, {
    virt_text = { { text, highlight_group } },
    virt_text_pos = INLINE_POSITION,
  })
end

return inline_virtual_text
