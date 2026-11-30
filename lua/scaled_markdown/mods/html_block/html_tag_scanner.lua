local html_tag_parser = require 'scaled_markdown.core.html.html_tag_parser'

local TAG_START_PATTERN = '<[%a/!?]'
local COMMENT_START = '<!--'
local COMMENT_END = '-->'
local TAG_END = '>'
local LINE_BREAK = '\n'

---@class html_tag_scanner
local html_tag_scanner = {}

---@param text string
---@return integer[]
local function build_line_starts(text)
  ---@type integer[]
  local line_starts = { 1 }
  local break_index = text:find(LINE_BREAK, 1, true)
  while break_index do
    line_starts[#line_starts + 1] = break_index + 1
    break_index = text:find(LINE_BREAK, break_index + 1, true)
  end
  return line_starts
end

---@param line_starts integer[]
---@param index integer
---@param start_row integer
---@param start_col integer
---@return integer row
---@return integer col
local function position_at(line_starts, index, start_row, start_col)
  local line_index = 1
  while line_starts[line_index + 1] and line_starts[line_index + 1] <= index do
    line_index = line_index + 1
  end
  local col_offset = line_index == 1 and start_col or 0
  return start_row + line_index - 1,
    index - line_starts[line_index] + col_offset
end

---@param text string
---@param tag_start integer
---@return integer?
local function find_tag_end(text, tag_start)
  local is_comment = text:sub(tag_start, tag_start + #COMMENT_START - 1)
    == COMMENT_START
  local closer = is_comment and COMMENT_END or TAG_END
  local _, closer_end = text:find(closer, tag_start + 1, true)
  return closer_end
end

---@param text string
---@param start_row integer
---@param start_col integer
---@return HtmlTagProps[]
function html_tag_scanner.scan(text, start_row, start_col)
  ---@type HtmlTagProps[]
  local tags = {}
  local line_starts = build_line_starts(text)
  local tag_start = text:find(TAG_START_PATTERN)
  while tag_start do
    local tag_end = find_tag_end(text, tag_start)
    if not tag_end then break end
    local tag_start_row, tag_start_col =
      position_at(line_starts, tag_start, start_row, start_col)
    local tag_end_row, tag_end_col =
      position_at(line_starts, tag_end, start_row, start_col)
    tags[#tags + 1] = html_tag_parser.parse(
      text:sub(tag_start, tag_end),
      tag_start_row,
      tag_start_col,
      tag_end_row,
      tag_end_col + 1
    )
    tag_start = text:find(TAG_START_PATTERN, tag_end + 1)
  end
  return tags
end

return html_tag_scanner
