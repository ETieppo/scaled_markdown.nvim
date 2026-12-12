local OPENING_DELIMITER_PATTERN = '^`+'
local CLOSING_DELIMITER_PATTERN = '`+$'

---@class inline_code_content
local inline_code_content = {}

---@param code_span_range TextRangeProps
---@param line_at fun(row: integer): string
---@return TextRangeProps
function inline_code_content.range(code_span_range, line_at)
  local first_line = line_at(code_span_range.start_row)
  local last_line = line_at(code_span_range.end_row)
  local opening_delimiter = first_line
    :sub(code_span_range.start_col + 1)
    :match(OPENING_DELIMITER_PATTERN) or ''
  local closing_delimiter = last_line
    :sub(1, code_span_range.end_col)
    :match(CLOSING_DELIMITER_PATTERN) or ''
  return {
    start_row = code_span_range.start_row,
    start_col = code_span_range.start_col + #opening_delimiter,
    end_row = code_span_range.end_row,
    end_col = code_span_range.end_col - #closing_delimiter,
  }
end

return inline_code_content
