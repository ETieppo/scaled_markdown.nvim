local table_cell_segments =
  require 'scaled_markdown.mods.table.table_cell_segments'
local text_word_wrapper =
  require 'scaled_markdown.core.layout.text_word_wrapper'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local WHITESPACE_PATTERN = '^%s$'
local WORD_SEPARATOR = ' '

---@class table_cell_wrapper
local table_cell_wrapper = {}

---@param cell_dto TableCellDto
---@return TableCellSegmentProps[]
local function flatten_characters(cell_dto)
  ---@type TableCellSegmentProps[]
  local characters = {}
  for _, segment in ipairs(cell_dto.segments) do
    for _, character in ipairs(utf8_text.split_characters(segment.text)) do
      characters[#characters + 1] = {
        text = character,
        is_code = segment.is_code,
        highlight = segment.highlight,
        styles = segment.styles,
      }
    end
  end
  return characters
end

---@param characters TableCellSegmentProps[]
---@param position integer
---@return integer
local function skip_whitespace(characters, position)
  while
    characters[position]
    and characters[position].text:match(WHITESPACE_PATTERN)
  do
    position = position + 1
  end
  return position
end

---@param line string
---@param characters TableCellSegmentProps[]
---@param position integer
---@return TableCellDto, integer
local function rebuild_line(line, characters, position)
  ---@type TableCellSegmentProps[]
  local segments = {}
  for _, character in ipairs(utf8_text.split_characters(line)) do
    if character == WORD_SEPARATOR then
      local separator = characters[position]
      table_cell_segments.append(
        segments,
        character,
        separator ~= nil and separator.is_code,
        separator and separator.highlight,
        separator and separator.styles
      )
      position = skip_whitespace(characters, position)
    else
      position = skip_whitespace(characters, position)
      local source_character = characters[position]
      table_cell_segments.append(
        segments,
        character,
        source_character and source_character.is_code or false,
        source_character and source_character.highlight,
        source_character and source_character.styles
      )
      position = position + 1
    end
  end
  return { text = line, segments = segments }, position
end

---@param cell_dto TableCellDto
---@param width integer
---@return TableCellDto[]
function table_cell_wrapper.wrap(cell_dto, width)
  if utf8_text.display_width(cell_dto.text) <= width then
    return { cell_dto }
  end
  local characters = flatten_characters(cell_dto)
  ---@type TableCellDto[]
  local line_dtos = {}
  local position = 1
  for _, line in
    ipairs(text_word_wrapper.wrap_display_width(cell_dto.text, width))
  do
    line_dtos[#line_dtos + 1], position =
      rebuild_line(line, characters, position)
  end
  return line_dtos
end

return table_cell_wrapper
