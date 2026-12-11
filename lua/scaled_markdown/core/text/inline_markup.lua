local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local node_children = require 'scaled_markdown.core.parser.node_children'
local text_index_range = require 'scaled_markdown.core.text.text_index_range'

local DELIMITER_CAPTURE = 'delimiter'
local LINK_CAPTURE = 'link'
local AUTOLINK_CAPTURE = 'autolink'
local ESCAPE_CAPTURE = 'escape'
local LINK_TEXT_NODE_TYPE = 'link_text'
local AUTOLINK_DELIMITER_WIDTH = 1
local ESCAPE_WIDTH = 1
local MARKUP_CHARACTERS_PATTERN = '[*_~`%[<\\]'
local MARKUP_QUERY = ([[
(emphasis_delimiter) @%s
(code_span_delimiter) @%s
(inline_link) @%s
(full_reference_link) @%s
(uri_autolink) @%s
(email_autolink) @%s
(backslash_escape) @%s
]]):format(
  DELIMITER_CAPTURE,
  DELIMITER_CAPTURE,
  LINK_CAPTURE,
  LINK_CAPTURE,
  AUTOLINK_CAPTURE,
  AUTOLINK_CAPTURE,
  ESCAPE_CAPTURE
)

---@class inline_markup
local inline_markup = {}

---@param ranges TextIndexRangeProps[]
---@param start_col integer
---@param end_col integer
local function add_range(ranges, start_col, end_col)
  if end_col > start_col then
    ranges[#ranges + 1] = { start_index = start_col + 1, end_index = end_col }
  end
end

---@param ranges TextIndexRangeProps[]
---@param node TSNode
local function add_link_ranges(ranges, node)
  local text_node = node_children.find_by_type(node, LINK_TEXT_NODE_TYPE)
  if not text_node then return end
  local _, start_col, _, end_col = node:range()
  local _, text_start_col, _, text_end_col = text_node:range()
  add_range(ranges, start_col, text_start_col)
  add_range(ranges, text_end_col, end_col)
end

---@param ranges TextIndexRangeProps[]
---@param capture_name string
---@param node TSNode
local function add_capture_ranges(ranges, capture_name, node)
  local _, start_col, _, end_col = node:range()
  if capture_name == DELIMITER_CAPTURE then
    add_range(ranges, start_col, end_col)
  elseif capture_name == LINK_CAPTURE then
    add_link_ranges(ranges, node)
  elseif capture_name == AUTOLINK_CAPTURE then
    add_range(ranges, start_col, start_col + AUTOLINK_DELIMITER_WIDTH)
    add_range(ranges, end_col - AUTOLINK_DELIMITER_WIDTH, end_col)
  elseif capture_name == ESCAPE_CAPTURE then
    add_range(ranges, start_col, start_col + ESCAPE_WIDTH)
  end
end

---@param text string
---@return TextIndexRangeProps[]
function inline_markup.syntax_ranges(text)
  ---@type TextIndexRangeProps[]
  local ranges = {}
  if not text:find(MARKUP_CHARACTERS_PATTERN) then return ranges end
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN_INLINE, MARKUP_QUERY)
  local root = markdown_tree.inline_root(text)
  for id, node in query:iter_captures(root, text) do
    add_capture_ranges(ranges, query.captures[id], node)
  end
  return ranges
end

---@param text string
---@return string
function inline_markup.strip(text)
  local ranges = inline_markup.syntax_ranges(text)
  table.sort(ranges, text_index_range.by_position)
  ---@type string[]
  local parts = {}
  local next_index = 1
  for _, range in ipairs(ranges) do
    if range.start_index >= next_index then
      parts[#parts + 1] = text:sub(next_index, range.start_index - 1)
      next_index = range.end_index + 1
    end
  end
  parts[#parts + 1] = text:sub(next_index)
  return table.concat(parts)
end

return inline_markup
