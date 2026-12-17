local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local image_link = require 'scaled_markdown.core.parser.image_link'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local node_children = require 'scaled_markdown.core.parser.node_children'

local DELIMITER_CAPTURE = 'delimiter'
local LINK_CAPTURE = 'link'
local IMAGE_CAPTURE = 'image'
local AUTOLINK_CAPTURE = 'autolink'
local ESCAPE_CAPTURE = 'escape'
local LINK_TEXT_NODE_TYPE = 'link_text'
local AUTOLINK_DELIMITER_WIDTH = CORE_CONSTANTS.AUTOLINK_DELIMITER_WIDTH
local ESCAPE_WIDTH = 1
local MARKUP_CHARACTERS_PATTERN = '[*_~`%[<\\]'
local MARKUP_QUERY = ([[
(emphasis_delimiter) @%s
(code_span_delimiter) @%s
(inline_link) @%s
(full_reference_link) @%s
(image) @%s
(uri_autolink) @%s
(email_autolink) @%s
(backslash_escape) @%s
]]):format(
  DELIMITER_CAPTURE,
  DELIMITER_CAPTURE,
  LINK_CAPTURE,
  LINK_CAPTURE,
  IMAGE_CAPTURE,
  AUTOLINK_CAPTURE,
  AUTOLINK_CAPTURE,
  ESCAPE_CAPTURE
)
local LINK_TEXT_CAPTURE = 'link_text'
local LINK_PATTERN = '[%[<]'
local LINK_TEXT_QUERY = ([[
(inline_link (link_text) @%s)
(full_reference_link (link_text) @%s)
(uri_autolink) @%s
(email_autolink) @%s
]]):format(
  LINK_TEXT_CAPTURE,
  LINK_TEXT_CAPTURE,
  AUTOLINK_CAPTURE,
  AUTOLINK_CAPTURE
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
---@param text_node TSNode
local function add_ranges_around(ranges, node, text_node)
  local _, start_col, _, end_col = node:range()
  local _, text_start_col, _, text_end_col = text_node:range()
  add_range(ranges, start_col, text_start_col)
  add_range(ranges, text_end_col, end_col)
end

---@param ranges TextIndexRangeProps[]
---@param node TSNode
local function add_link_ranges(ranges, node)
  local text_node = node_children.find_by_type(node, LINK_TEXT_NODE_TYPE)
  if text_node then add_ranges_around(ranges, node, text_node) end
end

---@param ranges TextIndexRangeProps[]
---@param node TSNode
local function add_image_ranges(ranges, node)
  local description_node = image_link.find_description(node)
  if description_node then
    add_ranges_around(ranges, node, description_node)
    return
  end
  local _, start_col, _, end_col = node:range()
  add_range(ranges, start_col, end_col)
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
  elseif capture_name == IMAGE_CAPTURE then
    add_image_ranges(ranges, node)
  elseif capture_name == AUTOLINK_CAPTURE then
    add_range(ranges, start_col, start_col + AUTOLINK_DELIMITER_WIDTH)
    add_range(ranges, end_col - AUTOLINK_DELIMITER_WIDTH, end_col)
  elseif capture_name == ESCAPE_CAPTURE then
    add_range(ranges, start_col, start_col + ESCAPE_WIDTH)
  end
end

---@param ranges TextIndexRangeProps[]
---@param capture_name string
---@param node TSNode
local function add_link_text_range(ranges, capture_name, node)
  local _, start_col, _, end_col = node:range()
  local delimiter_width = capture_name == AUTOLINK_CAPTURE
      and AUTOLINK_DELIMITER_WIDTH
    or 0
  add_range(ranges, start_col + delimiter_width, end_col - delimiter_width)
end

---@param text string
---@param needed_pattern string
---@param query_text string
---@param add fun(ranges: TextIndexRangeProps[], capture_name: string, node: TSNode)
---@return TextIndexRangeProps[]
local function collect_ranges(text, needed_pattern, query_text, add)
  ---@type TextIndexRangeProps[]
  local ranges = {}
  if not text:find(needed_pattern) then return ranges end
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN_INLINE, query_text)
  for id, node in query:iter_captures(markdown_tree.inline_root(text), text) do
    add(ranges, query.captures[id], node)
  end
  return ranges
end

---@param text string
---@return TextIndexRangeProps[]
function inline_markup.syntax_ranges(text)
  return collect_ranges(
    text,
    MARKUP_CHARACTERS_PATTERN,
    MARKUP_QUERY,
    add_capture_ranges
  )
end

---@param text string
---@return TextIndexRangeProps[]
function inline_markup.link_text_ranges(text)
  return collect_ranges(
    text,
    LINK_PATTERN,
    LINK_TEXT_QUERY,
    add_link_text_range
  )
end

return inline_markup
