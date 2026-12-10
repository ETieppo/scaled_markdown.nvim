local buffer_line = require 'scaled_markdown.core.buffer.buffer_line'
local node_children = require 'scaled_markdown.core.parser.node_children'
local node_range = require 'scaled_markdown.core.parser.node_range'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local DELIMITER_NODE_TYPE = 'fenced_code_block_delimiter'
local INFO_STRING_NODE_TYPE = 'info_string'
local LANGUAGE_NODE_TYPE = 'language'

---@class code_block_dto_builder
local code_block_dto_builder = {}

---@param info_string_node TSNode
---@param buf integer
---@return string
local function find_language(info_string_node, buf)
  local language_node =
    node_children.find_by_type(info_string_node, LANGUAGE_NODE_TYPE)
  if language_node then
    return vim.treesitter.get_node_text(language_node, buf)
  end
  return vim.trim(vim.treesitter.get_node_text(info_string_node, buf))
end

---@param buf integer
---@param first_row integer
---@param last_row integer
---@return integer
local function skip_trailing_blank_rows(buf, first_row, last_row)
  while last_row > first_row do
    if not utf8_text.is_blank(buffer_line.read(buf, last_row)) then break end
    last_row = last_row - 1
  end
  return last_row
end

---@param capture_dto CaptureProps
---@param buf integer
---@return CodeBlockProps
function code_block_dto_builder.build(capture_dto, buf)
  local delimiters =
    node_children.filter_by_type(capture_dto.node, DELIMITER_NODE_TYPE)
  local info_string_node =
    node_children.find_by_type(capture_dto.node, INFO_STRING_NODE_TYPE)
  local language = info_string_node and find_language(info_string_node, buf)
  local opening_fence_row = delimiters[1] and (delimiters[1]:range())
  local closing_fence_row = delimiters[2] and (delimiters[2]:range())
  local first_content_row = opening_fence_row and opening_fence_row + 1
    or capture_dto.start_row
  local node_last_row =
    node_range.last_row(capture_dto.end_row, capture_dto.end_col)

  return {
    language = language,
    left_col = capture_dto.start_col,
    opening_fence_row = opening_fence_row,
    closing_fence_row = closing_fence_row,
    first_content_row = first_content_row,
    last_content_row = closing_fence_row and closing_fence_row - 1
      or skip_trailing_blank_rows(buf, first_content_row, node_last_row),
  }
end

return code_block_dto_builder
