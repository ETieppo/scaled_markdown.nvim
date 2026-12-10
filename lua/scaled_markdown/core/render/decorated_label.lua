local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local inline_virtual_text =
  require 'scaled_markdown.core.render.inline_virtual_text'

---@class decorated_label
local decorated_label = {}

---@param writer ExtmarkWriterProps
---@param element TextRangeProps
---@param label TextRangeProps
---@param icon string
---@param icon_group string
---@param label_group string
function decorated_label.render(
  writer,
  element,
  label,
  icon,
  icon_group,
  label_group
)
  inline_virtual_text.add(
    writer,
    element.start_row,
    element.start_col,
    icon,
    icon_group
  )
  concealed_range.hide(
    writer,
    element.start_row,
    element.start_col,
    label.start_row,
    label.start_col
  )
  highlighted_range.apply_range(writer, label, label_group)
  concealed_range.hide(
    writer,
    label.end_row,
    label.end_col,
    element.end_row,
    element.end_col
  )
end

return decorated_label
