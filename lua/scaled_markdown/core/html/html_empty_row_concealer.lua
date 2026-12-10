local concealed_range = require 'scaled_markdown.core.render.concealed_range'

local WHITESPACE_PATTERN = '%s'

---@class html_empty_row_concealer
local html_empty_row_concealer = {}

---@param hidden_columns_by_row table<integer, table<integer, boolean>>
---@param row integer
---@param first_col integer
---@param last_col integer
local function mark_columns(hidden_columns_by_row, row, first_col, last_col)
  local hidden_columns = hidden_columns_by_row[row] or {}
  for col = first_col, last_col do
    hidden_columns[col] = true
  end
  hidden_columns_by_row[row] = hidden_columns
end

---@param hidden_tags HtmlTagProps[]
---@param line_at fun(row: integer): string
---@return table<integer, table<integer, boolean>>
local function collect_hidden_columns(hidden_tags, line_at)
  ---@type table<integer, table<integer, boolean>>
  local hidden_columns_by_row = {}
  for _, tag in ipairs(hidden_tags) do
    for row = tag.start_row, tag.end_row do
      local first_col = row == tag.start_row and tag.start_col or 0
      local last_col = row == tag.end_row and tag.end_col - 1
        or #line_at(row) - 1
      mark_columns(hidden_columns_by_row, row, first_col, last_col)
    end
  end
  return hidden_columns_by_row
end

---@param line string
---@param hidden_columns table<integer, boolean>
---@return boolean
local function is_fully_hidden(line, hidden_columns)
  for col = 0, #line - 1 do
    local is_visible_character = not hidden_columns[col]
      and not line:sub(col + 1, col + 1):match(WHITESPACE_PATTERN)
    if is_visible_character then return false end
  end
  return true
end

---@param state HtmlRenderStateProps
---@param line_at fun(row: integer): string
function html_empty_row_concealer.conceal(state, line_at)
  local hidden_columns_by_row =
    collect_hidden_columns(state.hidden_tags, line_at)
  for row, hidden_columns in pairs(hidden_columns_by_row) do
    if
      not state.anchored_rows[row]
      and is_fully_hidden(line_at(row), hidden_columns)
    then
      concealed_range.hide_line(state.writer, row)
    end
  end
end

return html_empty_row_concealer
