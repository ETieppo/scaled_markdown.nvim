local ALIGNMENT_ENUM = require 'scaled_markdown.mods.table.enums.alignment_enum'
local TABLE_ROW_KIND_ENUM =
  require 'scaled_markdown.mods.table.enums.table_row_kind_enum'
local border_line_builder =
  require 'scaled_markdown.core.border.border_line_builder'
local image_cells = require 'scaled_markdown.core.image.image_cells'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local table_cell_builder =
  require 'scaled_markdown.mods.table.table_cell_builder'
local table_cell_wrapper =
  require 'scaled_markdown.mods.table.table_cell_wrapper'
local table_highlight = require 'scaled_markdown.mods.table.highlight'
local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@alias LeadingWidthFunctionProps fun(free_width: integer): integer

---@type table<AlignmentEnum, LeadingWidthFunctionProps>
local LEADING_WIDTH_FUNCTION_BY_ALIGNMENT = {
  [ALIGNMENT_ENUM.LEFT] = function() return 0 end,
  [ALIGNMENT_ENUM.CENTER] = function(free_width)
    return math.floor(free_width / 2)
  end,
  [ALIGNMENT_ENUM.RIGHT] = function(free_width) return free_width end,
}
---@type TableCellDto
local EMPTY_CELL = { text = '', segments = {} }

---@class table_row_builder
local table_row_builder = {}

---@param cell_segment TableCellSegmentProps
---@param cell_highlights TableCellHighlightsProps
---@return string|string[]
local function resolve_highlight(cell_segment, cell_highlights)
  local own_highlight = cell_segment.highlight
    or cell_segment.is_code and cell_highlights.code
    or nil
  if not cell_segment.styles then
    return own_highlight or cell_highlights.text
  end
  local highlights =
    vim.list_extend({ cell_highlights.text }, cell_segment.styles)
  highlights[#highlights + 1] = own_highlight
  return highlights
end

---@param segments GradientSegmentProps[]
---@param cell_dto TableCellDto
---@param leading_width integer
---@param trailing_width integer
---@param cell_highlights TableCellHighlightsProps
local function append_cell_segments(
  segments,
  cell_dto,
  leading_width,
  trailing_width,
  cell_highlights
)
  segments[#segments + 1] =
    { text = string.rep(' ', leading_width), highlight = cell_highlights.text }
  for _, cell_segment in ipairs(cell_dto.segments) do
    segments[#segments + 1] = {
      text = cell_segment.text,
      highlight = resolve_highlight(cell_segment, cell_highlights),
    }
  end
  segments[#segments + 1] =
    { text = string.rep(' ', trailing_width), highlight = cell_highlights.text }
end

---@param cell_dtos TableCellDto[]
---@param cell_highlights TableCellHighlightsProps
---@param table_dto TableDto
---@param column_widths integer[]
---@param cell_padding integer
---@return GradientSegmentProps[]
local function build_cell_line_segments(
  cell_dtos,
  cell_highlights,
  table_dto,
  column_widths,
  cell_padding
)
  local vertical = border_line_builder.vertical()
  ---@type GradientSegmentProps[]
  local segments = { { text = vertical } }
  for column_index, column_width in ipairs(column_widths) do
    local cell_dto = cell_dtos[column_index] or EMPTY_CELL
    local leading_width, free_width = table_row_builder.leading_width(
      cell_dto,
      table_dto.alignments[column_index],
      column_width
    )
    append_cell_segments(
      segments,
      cell_dto,
      cell_padding + leading_width,
      cell_padding + free_width - leading_width,
      cell_highlights
    )
    segments[#segments + 1] = { text = vertical }
  end
  return segments
end

---@param cell_dto TableCellDto
---@param alignment AlignmentEnum?
---@param column_width integer
---@return integer leading_width
---@return integer free_width
function table_row_builder.leading_width(cell_dto, alignment, column_width)
  local free_width =
    math.max(0, column_width - utf8_text.display_width(cell_dto.text))
  local resolve_leading_width =
    LEADING_WIDTH_FUNCTION_BY_ALIGNMENT[alignment or ALIGNMENT_ENUM.LEFT]
  return resolve_leading_width(free_width), free_width
end

---@param cell_dto TableCellDto
---@param column_width integer
---@return TableCellDto[]
local function list_cell_lines(cell_dto, column_width)
  local picture = cell_dto.picture
  if not picture then return table_cell_wrapper.wrap(cell_dto, column_width) end
  ---@type TableCellDto[]
  local lines = {}
  for row_index = 1, picture.rows do
    lines[row_index] = cell_dto
    if picture.cells then
      local text, highlight = image_cells.read(picture.cells, row_index)
      lines[row_index] = {
        text = text,
        segments = { { text = text, is_code = false, highlight = highlight } },
      }
    end
  end
  return lines
end

---@param row_dto TableRowDto
---@param column_widths integer[]
---@return TableCellDto[][]
local function wrap_row_cells(row_dto, column_widths)
  ---@type TableCellDto[][]
  local cell_lines = {}
  for column_index, column_width in ipairs(column_widths) do
    local cell_dto = table_cell_builder.fit(
      row_dto.cells[column_index] or EMPTY_CELL,
      column_width
    )
    for line_index, line_dto in ipairs(list_cell_lines(cell_dto, column_width)) do
      cell_lines[line_index] = cell_lines[line_index] or {}
      cell_lines[line_index][column_index] = line_dto
    end
  end
  return cell_lines
end

---@param row_dto TableRowDto
---@param table_dto TableDto
---@param column_widths integer[]
---@param padded_widths integer[]
---@param cell_padding integer
---@param palette GradientPaletteProps
---@return [string, string][][]
function table_row_builder.build(
  row_dto,
  table_dto,
  column_widths,
  padded_widths,
  cell_padding,
  palette
)
  if row_dto.kind == TABLE_ROW_KIND_ENUM.DELIMITER then
    return {
      gradient_chunks.from_text(
        border_line_builder.build_grid_separator(padded_widths),
        nil,
        palette
      ),
    }
  end
  ---@type TableCellHighlightsProps
  local cell_highlights = {
    text = highlight_override.group(
      row_dto.kind == TABLE_ROW_KIND_ENUM.HEADER
          and table_highlight.GROUPS.HEADER_CELL
        or table_highlight.GROUPS.BODY_CELL,
      palette
    ),
    code = highlight_override.group(
      table_highlight.GROUPS.INLINE_CODE,
      palette
    ),
  }
  ---@type [string, string][][]
  local row_lines = {}
  for line_index, cell_dtos in ipairs(wrap_row_cells(row_dto, column_widths)) do
    row_lines[line_index] = gradient_chunks.from_segments(
      build_cell_line_segments(
        cell_dtos,
        cell_highlights,
        table_dto,
        column_widths,
        cell_padding
      ),
      nil,
      palette
    )
  end
  return row_lines
end

return table_row_builder
