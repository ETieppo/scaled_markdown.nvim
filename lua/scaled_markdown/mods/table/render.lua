local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local border_line_builder =
  require 'scaled_markdown.core.border.border_line_builder'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local node_width = require 'scaled_markdown.core.render.node_width'
local table_cell_builder =
  require 'scaled_markdown.mods.table.table_cell_builder'
local table_column_fitter =
  require 'scaled_markdown.mods.table.table_column_fitter'
local TABLE_ROW_KIND_ENUM =
  require 'scaled_markdown.mods.table.table_row_kind_enum'
local table_dto_builder = require 'scaled_markdown.mods.table.table_dto_builder'
local table_line_planner =
  require 'scaled_markdown.mods.table.table_line_planner'
local table_pictures = require 'scaled_markdown.mods.table.table_pictures'
local table_row_builder = require 'scaled_markdown.mods.table.table_row_builder'
local table_row_decoration =
  require 'scaled_markdown.mods.table.table_row_decoration'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

local HIDDEN_LINE = ''

---@alias TableContextProps RenderContextProps<TableConfigProps>

---@class table_render
local table_render = {}

---@param column_widths integer[]
---@param cell_padding integer
---@return integer[]
local function build_padded_widths(column_widths, cell_padding)
  ---@type integer[]
  local padded_widths = {}
  for column_index, column_width in ipairs(column_widths) do
    padded_widths[column_index] = column_width + cell_padding * 2
  end
  return padded_widths
end

---@param table_dto TableProps
---@return integer
local function count_body_rows(table_dto)
  local body_count = 0
  for _, row_dto in ipairs(table_dto.rows) do
    if row_dto.kind == TABLE_ROW_KIND_ENUM.BODY then
      body_count = body_count + 1
    end
  end
  return body_count
end

---@param row_dto TableRowProps
---@param lines TableVirtualLineProps[]
---@param body_index integer
---@param body_count integer
---@param mod_config TableConfigProps
---@return TableVirtualLineProps[], integer
local function decorate_body_row(
  row_dto,
  lines,
  body_index,
  body_count,
  mod_config
)
  if row_dto.kind ~= TABLE_ROW_KIND_ENUM.BODY then return lines, body_index end
  local next_body_index = body_index + 1
  return table_row_decoration.decorate(
    lines,
    next_body_index,
    next_body_index == body_count,
    mod_config
  ),
    next_body_index
end

---@param row integer
---@param table_dto TableProps
---@param context_dto TableContextProps
---@return integer
local function measure_source_width(row, table_dto, context_dto)
  return utf8_text.display_width(context_dto.line_at(row)) - table_dto.left_col
end

---@param table_dto TableProps
---@param context_dto TableContextProps
---@return integer?
local function find_following_row(table_dto, context_dto)
  local following_row = table_dto.rows[#table_dto.rows].row + 1
  if following_row >= vim.api.nvim_buf_line_count(context_dto.buf) then
    return nil
  end
  if context_dto.writer.is_revealed(following_row) then return nil end
  return following_row
end

---@param table_dto TableProps
---@param context_dto TableContextProps
---@return integer?
local function find_preceding_row(table_dto, context_dto)
  local preceding_row = table_dto.rows[1].row - 1
  if preceding_row < 0 then return nil end
  if context_dto.writer.is_revealed(preceding_row) then return nil end
  return preceding_row
end

---@param lines TableVirtualLineProps[]
---@param table_dto TableProps
---@return TableVirtualLineProps[]
local function indent_lines(lines, table_dto)
  ---@type [string, string]
  local indent_chunk =
    { string.rep(' ', table_dto.left_col), CORE_CONSTANTS.PADDING_HIGHLIGHT }
  ---@type TableVirtualLineProps[]
  local indented_lines = {}
  for line_index, chunks in ipairs(lines) do
    indented_lines[line_index] = { indent_chunk, unpack(chunks) }
  end
  return indented_lines
end

---@param anchor_dto TableAnchorProps
---@param table_dto TableProps
---@param context_dto TableContextProps
---@param writer ExtmarkWriterProps
local function overlay_anchor(anchor_dto, table_dto, context_dto, writer)
  local chunks = anchor_dto.overlay_line
  if not chunks then return end
  local uncovered_width = measure_source_width(
    anchor_dto.row,
    table_dto,
    context_dto
  ) - virtual_text_chunks.measure_width(chunks)
  if uncovered_width > 0 then
    chunks[#chunks + 1] =
      { string.rep(' ', uncovered_width), CORE_CONSTANTS.PADDING_HIGHLIGHT }
  end
  writer.set_extmark(anchor_dto.row, table_dto.left_col, {
    virt_text = chunks,
    virt_text_pos = 'overlay',
  })
end

---@param plan_dto TableLinePlanProps
---@param table_dto TableProps
---@param context_dto TableContextProps
---@param writer_by_row table<integer, ExtmarkWriterProps>
local function write_plan(plan_dto, table_dto, context_dto, writer_by_row)
  for _, row in ipairs(plan_dto.concealed_rows) do
    local writer = writer_by_row[row] or context_dto.writer
    writer.set_extmark(row, 0, { conceal_lines = HIDDEN_LINE })
  end
  for _, anchor_dto in ipairs(plan_dto.anchors) do
    local writer = writer_by_row[anchor_dto.row] or context_dto.writer
    overlay_anchor(anchor_dto, table_dto, context_dto, writer)
    if #anchor_dto.lines_above > 0 then
      writer.set_extmark(anchor_dto.row, 0, {
        virt_lines = indent_lines(anchor_dto.lines_above, table_dto),
        virt_lines_above = true,
      })
    end
    if #anchor_dto.lines_below > 0 then
      writer.set_extmark(anchor_dto.row, 0, {
        virt_lines = indent_lines(anchor_dto.lines_below, table_dto),
      })
    end
  end
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function table_render.render(capture_dto, mod_context_dto)
  ---@type TableContextProps
  local context_dto = mod_context_dto
  local mod_config = context_dto.mod_config
  local available_width = node_width.resolve(
    context_dto.text_area_width,
    mod_config
  ) - capture_dto.start_col
  local resolve_limits = table_pictures.limits(context_dto, capture_dto)
  local table_dto = table_dto_builder.build(
    capture_dto,
    context_dto.buf,
    mod_config.min_column_width,
    table_pictures.loader(context_dto, resolve_limits),
    table_cell_builder.new(context_dto, resolve_limits)
  )
  if #table_dto.rows == 0 or #table_dto.column_widths == 0 then return end
  local column_widths = table_column_fitter.fit(
    table_dto.column_widths,
    mod_config.cell_padding,
    mod_config.min_column_width,
    available_width
  )
  if not column_widths then return end
  local padded_widths =
    build_padded_widths(column_widths, mod_config.cell_padding)
  ---@type TablePicturesByLineProps
  local pictures_by_line = {}
  ---@type table<integer, ExtmarkWriterProps>
  local writer_by_row = {}
  ---@type TableRowEntryProps[]
  local entries = {}
  local body_count = count_body_rows(table_dto)
  local body_index = 0
  for _, row_dto in ipairs(table_dto.rows) do
    local row_lines, decorated_body_index = decorate_body_row(
      row_dto,
      table_row_builder.build(
        row_dto,
        table_dto,
        column_widths,
        padded_widths,
        mod_config.cell_padding,
        mod_config
      ),
      body_index,
      body_count,
      mod_config
    )
    body_index = decorated_body_index
    local row = row_dto.row
    local is_wide = measure_source_width(row, table_dto, context_dto)
      > available_width
    writer_by_row[row] = context_dto.writer
    if table_pictures.has_any(row_dto) then
      writer_by_row[row] = context_dto.writer.until_edited
      pictures_by_line[row_lines[1]] = table_pictures.locate(
        row_dto,
        table_dto,
        column_widths,
        mod_config.cell_padding,
        is_wide
      )
    end
    entries[#entries + 1] = {
      row = row,
      lines = row_lines,
      is_wide = is_wide,
      is_revealed = writer_by_row[row].is_revealed(row),
    }
  end
  local plan_dto = table_line_planner.plan(
    gradient_chunks.from_text(
      border_line_builder.build_grid_top(padded_widths),
      nil,
      mod_config
    ),
    entries,
    gradient_chunks.from_text(
      border_line_builder.build_grid_bottom(padded_widths),
      nil,
      mod_config
    ),
    find_preceding_row(table_dto, context_dto),
    find_following_row(table_dto, context_dto)
  )
  if not plan_dto then return end
  write_plan(plan_dto, table_dto, context_dto, writer_by_row)
  table_pictures.place(context_dto.buf, plan_dto, pictures_by_line)
end

return table_render
