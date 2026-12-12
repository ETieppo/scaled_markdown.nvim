local HIDDEN_TEXT = ''
local HIDDEN_LINE = ''

---@class concealed_range
local concealed_range = {}

---@param conceal string|true
---@return string
function concealed_range.replacement_text(conceal)
  return conceal == true and HIDDEN_TEXT or conceal --[[@as string]]
end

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

---@param writer ExtmarkWriterProps
---@param range TextRangeProps
function concealed_range.hide_range(writer, range)
  concealed_range.hide(
    writer,
    range.start_row,
    range.start_col,
    range.end_row,
    range.end_col
  )
end

---@param writer ExtmarkWriterProps
---@param row integer
function concealed_range.hide_line(writer, row)
  writer.set_extmark(row, 0, { conceal_lines = HIDDEN_LINE })
end

return concealed_range
