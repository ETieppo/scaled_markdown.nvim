local HIDDEN_TEXT = ''

---@class concealed_range
local concealed_range = {}

---@param writer ExtmarkWriterProps
---@param start_row integer
---@param start_col integer
---@param end_row integer
---@param end_col integer
function concealed_range.hide(
  writer,
  start_row,
  start_col,
  end_row,
  end_col
)
  writer.set_extmark(start_row, start_col, {
    end_row = end_row,
    end_col = end_col,
    conceal = HIDDEN_TEXT,
  })
end

return concealed_range
