local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local html_element_pairer =
  require 'scaled_markdown.core.html.html_element_pairer'
local html_tag_scanner = require 'scaled_markdown.core.html.html_tag_scanner'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local node_range = require 'scaled_markdown.core.parser.node_range'

local HTML_BLOCK_NODE_TYPE = 'html_block'
local PARAGRAPH_NODE_TYPE = 'paragraph'
local OPENING_TAG_PATTERN = '^%s*<%a'
local TEXT_BLOCK_QUERY = '[(html_block) (paragraph)] @text_block'
local SECTION_TEXT_BLOCK_QUERY =
  '(section [(html_block) (paragraph)] @text_block)'
local ALIGN_ATTRIBUTE = 'align'
local CENTER_ALIGNMENT = 'center'

---@class HtmlAlignmentCacheProps
---@field changedtick integer
---@field ranges TextRangeProps[]
---@field text_rows table<integer, boolean>

---@class html_alignment
local html_alignment = {}

---@type table<integer, HtmlAlignmentCacheProps>
local cache_by_buffer = {}

---@param node TSNode
---@param text string
---@return boolean
local function is_html(node, text)
  return node:type() == HTML_BLOCK_NODE_TYPE
    or (
      node:type() == PARAGRAPH_NODE_TYPE
      and text:match(OPENING_TAG_PATTERN) ~= nil
    )
end

---@param root TSNode
---@param buf integer
---@return HtmlTagProps[]
local function collect_block_tags(root, buf)
  ---@type HtmlTagProps[]
  local tags = {}
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN, TEXT_BLOCK_QUERY)
  for _, text_block in query:iter_captures(root, buf) do
    local text = vim.treesitter.get_node_text(text_block, buf)
    if is_html(text_block, text) then
      local start_row, start_col = text_block:range()
      vim.list_extend(tags, html_tag_scanner.scan(text, start_row, start_col))
    end
  end
  return tags
end

---@param root TSNode
---@param buf integer
---@return table<integer, boolean>
local function collect_text_rows(root, buf)
  ---@type table<integer, boolean>
  local text_rows = {}
  local query =
    vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN, SECTION_TEXT_BLOCK_QUERY)
  for _, text_block in query:iter_captures(root, buf) do
    local start_row, _, end_row, end_col = text_block:range()
    for row = start_row, node_range.last_row(end_row, end_col) do
      text_rows[row] = true
    end
  end
  return text_rows
end

---@param buf integer
---@return boolean
local function mentions_alignment(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local text = table.concat(lines, '\n'):lower()
  return text:find(ALIGN_ATTRIBUTE, 1, true) ~= nil
end

---@param buf integer
---@return TextRangeProps[] ranges
---@return table<integer, boolean> text_rows
local function build_ranges(buf)
  ---@type TextRangeProps[]
  local ranges = {}
  if not mentions_alignment(buf) then return ranges, {} end
  local root = markdown_tree.root(buf)
  if not root then return ranges, {} end
  local tags = collect_block_tags(root, buf)
  for _, element in ipairs(html_element_pairer.pair(tags)) do
    local opening_tag, closing_tag = element.opening_tag, element.closing_tag
    if
      closing_tag
      and (opening_tag.attributes[ALIGN_ATTRIBUTE] or ''):lower()
        == CENTER_ALIGNMENT
    then
      ranges[#ranges + 1] = {
        start_row = opening_tag.end_row,
        start_col = opening_tag.end_col,
        end_row = closing_tag.start_row,
        end_col = closing_tag.start_col,
      }
    end
  end
  return ranges, #ranges > 0 and collect_text_rows(root, buf) or {}
end

---@param buf integer
---@return HtmlAlignmentCacheProps
local function resolve(buf)
  local changedtick = vim.api.nvim_buf_get_changedtick(buf)
  local cached = cache_by_buffer[buf]
  if cached and cached.changedtick == changedtick then return cached end
  local ranges, text_rows = build_ranges(buf)
  ---@type HtmlAlignmentCacheProps
  local alignment =
    { changedtick = changedtick, ranges = ranges, text_rows = text_rows }
  cache_by_buffer[buf] = alignment
  return alignment
end

---@param first_row integer
---@param first_col integer
---@param second_row integer
---@param second_col integer
---@return boolean
local function is_before(first_row, first_col, second_row, second_col)
  return first_row < second_row
    or (first_row == second_row and first_col <= second_col)
end

---@param buf integer
---@param row integer
---@param start_col integer
---@param end_col integer
---@return boolean
function html_alignment.is_centered(buf, row, start_col, end_col)
  for _, range in ipairs(resolve(buf).ranges) do
    if
      is_before(range.start_row, range.start_col, row, start_col)
      and is_before(row, end_col, range.end_row, range.end_col)
    then
      return true
    end
  end
  return false
end

---@param buf integer
function html_alignment.release(buf) cache_by_buffer[buf] = nil end

---@param buf integer
---@param first_row integer
---@param last_row integer
---@return integer[]
function html_alignment.list_text_rows(buf, first_row, last_row)
  local alignment = resolve(buf)
  ---@type table<integer, boolean>
  local is_listed = {}
  for _, range in ipairs(alignment.ranges) do
    local start_row = math.max(first_row, range.start_row)
    for row = start_row, math.min(last_row, range.end_row) do
      is_listed[row] = alignment.text_rows[row]
    end
  end
  local rows = vim.tbl_keys(is_listed)
  table.sort(rows)
  return rows
end

return html_alignment
