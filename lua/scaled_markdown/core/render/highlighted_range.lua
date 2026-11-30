---@class highlighted_range
local highlighted_range = {}

---@param writer ExtmarkWriterProps
---@param start_row integer
---@param start_col integer
---@param end_row integer
---@param end_col integer
---@param highlight_group string
function highlighted_range.apply(
  writer,
  start_row,
  start_col,
  end_row,
  end_col,
  highlight_group
)
  writer.set_extmark(start_row, start_col, {
    end_row = end_row,
    end_col = end_col,
    hl_group = highlight_group,
  })
end

return highlighted_range
