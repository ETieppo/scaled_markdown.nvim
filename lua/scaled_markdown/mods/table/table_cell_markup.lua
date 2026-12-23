local image_link = require 'scaled_markdown.core.parser.image_link'
local index_range = require 'scaled_markdown.core.text.index_range'
local inline_markup = require 'scaled_markdown.core.text.inline_markup'
local table_cell_segments =
  require 'scaled_markdown.mods.table.table_cell_segments'

local ESCAPE_CHARACTER = '\\'

---@class table_cell_markup
local table_cell_markup = {}

---@param text string
---@return TextIndexRangeProps[]
local function read_image_ranges(text)
  ---@type TextIndexRangeProps[]
  local ranges = {}
  for _, image_node in ipairs(image_link.find_all(text)) do
    local _, start_col, _, end_col = image_node:range()
    ranges[#ranges + 1] = { start_index = start_col + 1, end_index = end_col }
  end
  return ranges
end

---@param text string
---@return TextIndexRangeProps[]
local function read_hidden_ranges(text)
  local image_ranges = read_image_ranges(text)
  return vim.tbl_filter(
    ---@param range TextIndexRangeProps
    ---@return boolean
    function(range)
      return not index_range.any_contains(image_ranges, range.start_index)
    end,
    inline_markup.syntax_ranges(text)
  )
end

---@param text string
---@param styles? InlineStyleProps[]
---@return TableCellMarkupProps
function table_cell_markup.read(text, styles)
  return {
    text = text,
    hidden_ranges = read_hidden_ranges(text),
    styles = styles or {},
  }
end

---@param markup TableCellMarkupProps
---@param index integer
---@return boolean
function table_cell_markup.is_escaped(markup, index)
  return markup.text:sub(index - 1, index - 1) == ESCAPE_CHARACTER
    and index_range.any_contains(markup.hidden_ranges, index - 1)
end

---@param markup TableCellMarkupProps
---@param index integer
---@return string[]?
function table_cell_markup.styles_at(markup, index)
  ---@type string[]
  local highlights = {}
  for _, style in ipairs(markup.styles) do
    if
      index_range.any_contains({ style }, index)
      and not vim.list_contains(highlights, style.highlight)
    then
      highlights[#highlights + 1] = style.highlight
    end
  end
  return #highlights > 0 and highlights or nil
end

---@param markup TableCellMarkupProps
---@param start_index integer
---@param end_index integer
---@return integer[]
local function list_piece_starts(markup, start_index, end_index)
  ---@type table<integer, boolean>
  local is_start = { [start_index] = true }
  for _, ranges in ipairs { markup.hidden_ranges, markup.styles } do
    for _, range in ipairs(ranges) do
      is_start[range.start_index] = true
      is_start[range.end_index + 1] = true
    end
  end
  local starts = vim.tbl_filter(
    ---@param index integer
    ---@return boolean
    function(index) return index >= start_index and index <= end_index end,
    vim.tbl_keys(is_start)
  )
  table.sort(starts)
  return starts
end

---@param segments TableCellSegmentProps[]
---@param markup TableCellMarkupProps
---@param start_index integer
---@param end_index integer
---@param is_code boolean
function table_cell_markup.append_visible(
  segments,
  markup,
  start_index,
  end_index,
  is_code
)
  local starts = list_piece_starts(markup, start_index, end_index)
  for position, piece_start in ipairs(starts) do
    if
      is_code
      or not index_range.any_contains(markup.hidden_ranges, piece_start)
    then
      local piece_end = (starts[position + 1] or end_index + 1) - 1
      table_cell_segments.append(
        segments,
        markup.text:sub(piece_start, piece_end),
        is_code,
        nil,
        table_cell_markup.styles_at(markup, piece_start)
      )
    end
  end
end

return table_cell_markup
