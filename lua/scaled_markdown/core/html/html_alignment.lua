local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local html_element_pairer =
  require 'scaled_markdown.core.html.html_element_pairer'
local html_tag_scanner = require 'scaled_markdown.core.html.html_tag_scanner'

local HTML_BLOCK_NODE_TYPE = 'html_block'
local PARAGRAPH_NODE_TYPE = 'paragraph'
local OPENING_TAG_PATTERN = '^%s*<%a'
local SECTION_NODE_TYPE = 'section'
---@type table<string, boolean>
local TEXT_NODE_TYPES =
  { [HTML_BLOCK_NODE_TYPE] = true, [PARAGRAPH_NODE_TYPE] = true }
local ALIGN_ATTRIBUTE = 'align'
local CENTER_ALIGNMENT = 'center'

---@class HtmlCenteredRangeProps
---@field start_row integer
---@field start_col integer
---@field end_row integer
---@field end_col integer

---@class HtmlAlignmentCacheProps
---@field buf integer
---@field changedtick integer
---@field ranges HtmlCenteredRangeProps[]
---@field text_rows table<integer, boolean>

---@class html_alignment
local html_alignment = {}

---@type HtmlAlignmentCacheProps?
local cache = nil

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

---@param node TSNode
---@param buf integer
---@param tags HtmlTagProps[]
local function collect_block_tags(node, buf, tags)
  for child in node:iter_children() do
    if TEXT_NODE_TYPES[child:type()] then
      local text = vim.treesitter.get_node_text(child, buf)
      local start_row, start_col = child:range()
      if is_html(child, text) then
        vim.list_extend(tags, html_tag_scanner.scan(text, start_row, start_col))
      end
    elseif child:named_child_count() > 0 then
      collect_block_tags(child, buf, tags)
    end
  end
end

---@param node TSNode
---@param text_rows table<integer, boolean>
local function collect_text_rows(node, text_rows)
  for child in node:iter_children() do
    if child:type() == SECTION_NODE_TYPE then
      collect_text_rows(child, text_rows)
    elseif TEXT_NODE_TYPES[child:type()] then
      local start_row, _, end_row, end_col = child:range()
      for row = start_row, end_col == 0 and end_row - 1 or end_row do
        text_rows[row] = true
      end
    end
  end
end

---@param buf integer
---@return boolean
local function mentions_alignment(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local text = table.concat(lines, '\n'):lower()
  return text:find(ALIGN_ATTRIBUTE, 1, true) ~= nil
end

---@param buf integer
---@return HtmlCenteredRangeProps[] ranges
---@return table<integer, boolean> text_rows
local function build_ranges(buf)
  ---@type HtmlCenteredRangeProps[]
  local ranges = {}
  ---@type table<integer, boolean>
  local text_rows = {}
  if not mentions_alignment(buf) then return ranges, text_rows end
  local ok, parser = pcall(
    vim.treesitter.get_parser,
    buf,
    LANGUAGE_ENUM.MARKDOWN,
    { error = false }
  )
  if not ok or not parser then return ranges, text_rows end
  local tree = parser:parse()[1]
  if not tree then return ranges, text_rows end
  ---@type HtmlTagProps[]
  local tags = {}
  collect_block_tags(tree:root(), buf, tags)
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
  if #ranges > 0 then collect_text_rows(tree:root(), text_rows) end
  return ranges, text_rows
end

---@param buf integer
---@return HtmlAlignmentCacheProps
local function resolve(buf)
  local changedtick = vim.api.nvim_buf_get_changedtick(buf)
  if not (cache and cache.buf == buf and cache.changedtick == changedtick) then
    local ranges, text_rows = build_ranges(buf)
    cache = {
      buf = buf,
      changedtick = changedtick,
      ranges = ranges,
      text_rows = text_rows,
    }
  end
  return cache --[[@as HtmlAlignmentCacheProps]]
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
