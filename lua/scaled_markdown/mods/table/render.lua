local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local border_line_builder =
  require 'scaled_markdown.core.border.border_line_builder'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local table_column_fitter =
  require 'scaled_markdown.mods.table.table_column_fitter'
local table_dto_builder = require 'scaled_markdown.mods.table.table_dto_builder'
local table_line_planner =
  require 'scaled_markdown.mods.table.table_line_planner'
local table_row_builder = require 'scaled_markdown.mods.table.table_row_builder'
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
local function overlay_anchor(anchor_dto, table_dto, context_dto)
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
  context_dto.writer.set_extmark(anchor_dto.row, table_dto.left_col, {
    virt_text = chunks,
    virt_text_pos = 'overlay',
  })
end

---@param plan_dto TableLinePlanProps
---@param table_dto TableProps
---@param context_dto TableContextProps
local function write_plan(plan_dto, table_dto, context_dto)
  for _, row in ipairs(plan_dto.concealed_rows) do
    context_dto.writer.set_extmark(row, 0, { conceal_lines = HIDDEN_LINE })
  end
  for _, anchor_dto in ipairs(plan_dto.anchors) do
    overlay_anchor(anchor_dto, table_dto, context_dto)
    if #anchor_dto.lines_above > 0 then
      context_dto.writer.set_extmark(anchor_dto.row, 0, {
        virt_lines = indent_lines(anchor_dto.lines_above, table_dto),
        virt_lines_above = true,
      })
    end
    if #anchor_dto.lines_below > 0 then
      context_dto.writer.set_extmark(anchor_dto.row, 0, {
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
  local table_dto = table_dto_builder.build(
    capture_dto,
    context_dto.buf,
    mod_config.min_column_width
  )
  if #table_dto.rows == 0 or #table_dto.column_widths == 0 then return end
  local available_width = context_dto.text_area_width - table_dto.left_col
  local column_widths = table_column_fitter.fit(
    table_dto.column_widths,
    mod_config.cell_padding,
    mod_config.min_column_width,
    available_width
  )
  if not column_widths then return end
  local padded_widths =
    build_padded_widths(column_widths, mod_config.cell_padding)
  ---@type TableRowEntryProps[]
  local entries = {}
  for _, row_dto in ipairs(table_dto.rows) do
    entries[#entries + 1] = {
      row = row_dto.row,
      lines = table_row_builder.build(
        row_dto,
        table_dto,
        column_widths,
        padded_widths,
        mod_config.cell_padding
      ),
      is_wide = measure_source_width(row_dto.row, table_dto, context_dto)
        > available_width,
      is_revealed = context_dto.writer.is_revealed(row_dto.row),
    }
  end
  local plan_dto = table_line_planner.plan(
    gradient_chunks.from_text(border_line_builder.build_grid_top(padded_widths)),
    entries,
    gradient_chunks.from_text(
      border_line_builder.build_grid_bottom(padded_widths)
    ),
    find_preceding_row(table_dto, context_dto),
    find_following_row(table_dto, context_dto)
  )
  if not plan_dto then return end
  write_plan(plan_dto, table_dto, context_dto)
end

return table_render
