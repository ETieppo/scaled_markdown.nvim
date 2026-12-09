local ALIGNMENT_ENUM = require 'scaled_markdown.mods.table.alignment_enum'
local TABLE_ROW_KIND_ENUM =
  require 'scaled_markdown.mods.table.table_row_kind_enum'
local table_cell_parser = require 'scaled_markdown.mods.table.table_cell_parser'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@type table<string, TableRowKindEnum>
local ROW_KIND_BY_NODE_TYPE = {
  pipe_table_header = TABLE_ROW_KIND_ENUM.HEADER,
  pipe_table_delimiter_row = TABLE_ROW_KIND_ENUM.DELIMITER,
  pipe_table_row = TABLE_ROW_KIND_ENUM.BODY,
}
local CELL_NODE_TYPE = 'pipe_table_cell'
local DELIMITER_CELL_NODE_TYPE = 'pipe_table_delimiter_cell'
---@type table<string, boolean>
local CELL_NODE_TYPES =
  { [CELL_NODE_TYPE] = true, [DELIMITER_CELL_NODE_TYPE] = true }
local ALIGN_LEFT_NODE_TYPE = 'pipe_table_align_left'
local ALIGN_RIGHT_NODE_TYPE = 'pipe_table_align_right'
local PICTURE_FILL = ' '

---@type TablePictureLoaderProps
local function load_no_picture() return nil end

---@class table_dto_builder
local table_dto_builder = {}

---@param delimiter_cell_node TSNode
---@return AlignmentEnum
local function resolve_alignment(delimiter_cell_node)
  local has_left, has_right = false, false
  for child in delimiter_cell_node:iter_children() do
    has_left = has_left or child:type() == ALIGN_LEFT_NODE_TYPE
    has_right = has_right or child:type() == ALIGN_RIGHT_NODE_TYPE
  end
  if has_left and has_right then return ALIGNMENT_ENUM.CENTER end
  return has_right and ALIGNMENT_ENUM.RIGHT or ALIGNMENT_ENUM.LEFT
end

---@param row_node TSNode
---@param row_kind TableRowKindEnum
---@param buf integer
---@param load_picture TablePictureLoaderProps
---@param build_cell TableCellBuilderProps
---@return TableRowProps
local function collect_row(row_node, row_kind, buf, load_picture, build_cell)
  ---@type TableRowProps
  local row_dto =
    { row = (row_node:range()), kind = row_kind, cells = {}, alignments = {} }
  for child in row_node:iter_children() do
    if child:type() == CELL_NODE_TYPE then
      local text = utf8_text.trim(vim.treesitter.get_node_text(child, buf))
      local picture, is_hidden = load_picture(text)
      ---@type TableCellProps
      local cell_dto
      if picture or is_hidden then
        cell_dto = table_cell_parser.parse(
          PICTURE_FILL:rep(picture and picture.columns or 0)
        )
        cell_dto.picture = picture
      else
        cell_dto = build_cell(text)
      end
      local _, start_col, _, end_col = child:range()
      cell_dto.start_col, cell_dto.end_col = start_col, end_col
      row_dto.cells[#row_dto.cells + 1] = cell_dto
    elseif child:type() == DELIMITER_CELL_NODE_TYPE then
      row_dto.alignments[#row_dto.alignments + 1] = resolve_alignment(child)
    end
  end
  return row_dto
end

---@param row_dtos TableRowProps[]
---@param column_count integer
---@param min_column_width integer
---@return integer[]
local function compute_column_widths(row_dtos, column_count, min_column_width)
  ---@type integer[]
  local column_widths = {}
  for column_index = 1, column_count do
    column_widths[column_index] = min_column_width
    for _, row_dto in ipairs(row_dtos) do
      local cell_dto = row_dto.cells[column_index]
      column_widths[column_index] = math.max(
        column_widths[column_index],
        cell_dto and utf8_text.display_width(cell_dto.text) or 0
      )
    end
  end
  return column_widths
end

---@param table_node TSNode
---@return integer
function table_dto_builder.count_columns(table_node)
  local column_count = 0
  for row_node in table_node:iter_children() do
    if ROW_KIND_BY_NODE_TYPE[row_node:type()] then
      local cell_count = 0
      for cell_node in row_node:iter_children() do
        if CELL_NODE_TYPES[cell_node:type()] then
          cell_count = cell_count + 1
        end
      end
      column_count = math.max(column_count, cell_count)
    end
  end
  return column_count
end

---@param capture_dto CaptureProps
---@param buf integer
---@param min_column_width integer
---@param load_picture? TablePictureLoaderProps
---@param build_cell? TableCellBuilderProps
---@return TableProps
function table_dto_builder.build(
  capture_dto,
  buf,
  min_column_width,
  load_picture,
  build_cell
)
  ---@type TableRowProps[]
  local row_dtos = {}
  ---@type AlignmentEnum[]
  local alignments = {}
  local column_count = 0
  for child in capture_dto.node:iter_children() do
    local row_kind = ROW_KIND_BY_NODE_TYPE[child:type()]
    if row_kind then
      local row_dto = collect_row(
        child,
        row_kind,
        buf,
        load_picture or load_no_picture,
        build_cell or table_cell_parser.parse
      )
      row_dtos[#row_dtos + 1] = row_dto
      if row_kind == TABLE_ROW_KIND_ENUM.DELIMITER then
        alignments = row_dto.alignments
      end
      column_count = math.max(column_count, #row_dto.cells, #row_dto.alignments)
    end
  end
  return {
    left_col = capture_dto.start_col,
    rows = row_dtos,
    alignments = alignments,
    column_widths = compute_column_widths(
      row_dtos,
      column_count,
      min_column_width
    ),
  }
end

return table_dto_builder
