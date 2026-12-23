local image_link = require 'scaled_markdown.core.parser.image_link'
local index_range = require 'scaled_markdown.core.text.index_range'
local inline_markup = require 'scaled_markdown.core.text.inline_markup'
local table_cell_segments =
  require 'scaled_markdown.mods.table.table_cell_segments'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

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
  local index = start_index
  for _, character in
    ipairs(utf8_text.split_characters(markup.text:sub(start_index, end_index)))
  do
    if is_code or not index_range.any_contains(markup.hidden_ranges, index) then
      table_cell_segments.append(
        segments,
        character,
        is_code,
        nil,
        table_cell_markup.styles_at(markup, index)
      )
    end
    index = index + #character
  end
end

return table_cell_markup
