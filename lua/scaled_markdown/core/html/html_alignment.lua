local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local html_element_pairer =
  require 'scaled_markdown.core.html.html_element_pairer'
local html_tag_scanner = require 'scaled_markdown.core.html.html_tag_scanner'

local HTML_BLOCK_NODE_TYPE = 'html_block'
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

---@class html_alignment
local html_alignment = {}

---@type HtmlAlignmentCacheProps?
local cache = nil

---@param node TSNode
---@param buf integer
---@param tags HtmlTagProps[]
local function collect_block_tags(node, buf, tags)
  for child in node:iter_children() do
    if child:type() == HTML_BLOCK_NODE_TYPE then
      local start_row, start_col = child:range()
      vim.list_extend(
        tags,
        html_tag_scanner.scan(
          vim.treesitter.get_node_text(child, buf),
          start_row,
          start_col
        )
      )
    elseif child:named_child_count() > 0 then
      collect_block_tags(child, buf, tags)
    end
  end
end

---@param buf integer
---@return HtmlCenteredRangeProps[]
local function build_ranges(buf)
  ---@type HtmlCenteredRangeProps[]
  local ranges = {}
  local ok, parser = pcall(
    vim.treesitter.get_parser,
    buf,
    LANGUAGE_ENUM.MARKDOWN,
    { error = false }
  )
  if not ok or not parser then return ranges end
  local tree = parser:parse()[1]
  if not tree then return ranges end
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
  return ranges
end

---@param buf integer
---@return HtmlCenteredRangeProps[]
local function centered_ranges(buf)
  local changedtick = vim.api.nvim_buf_get_changedtick(buf)
  if not (cache and cache.buf == buf and cache.changedtick == changedtick) then
    cache = { buf = buf, changedtick = changedtick, ranges = build_ranges(buf) }
  end
  return cache.ranges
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
  for _, range in ipairs(centered_ranges(buf)) do
    if
      is_before(range.start_row, range.start_col, row, start_col)
      and is_before(row, end_col, range.end_row, range.end_col)
    then
      return true
    end
  end
  return false
end

return html_alignment
