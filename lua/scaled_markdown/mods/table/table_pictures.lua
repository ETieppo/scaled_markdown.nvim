local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_source = require 'scaled_markdown.core.image.image_source'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local node_width = require 'scaled_markdown.core.render.node_width'
local picture_request = require 'scaled_markdown.core.image.picture_request'
local shared_text_area = require 'scaled_markdown.core.render.shared_text_area'
local table_cell_builder =
  require 'scaled_markdown.mods.table.table_cell_builder'
local table_cell_picture =
  require 'scaled_markdown.mods.table.table_cell_picture'
local table_column_fitter =
  require 'scaled_markdown.mods.table.table_column_fitter'
local table_dto_builder = require 'scaled_markdown.mods.table.dto_builder'
local table_row_builder = require 'scaled_markdown.mods.table.table_row_builder'

local BORDER_WIDTH = 1
local SURROUNDING_BORDER_ROWS = 2

---@class TableLinePictureProps
---@field col_offset integer
---@field image_id integer
---@field picture? PlacedPictureProps
---@field source PlacementSourceProps
---@field hides_source boolean

---@alias TablePicturesByLineProps table<TableVirtualLineProps, TableLinePictureProps[]>

---@class table_pictures
local table_pictures = {}

---@param context_dto TableContextDto
---@param capture_dto CaptureDto
---@param area SharedTextAreaProps
---@return integer
local function measure_max_columns(context_dto, capture_dto, area)
  local column_count = table_dto_builder.count_columns(capture_dto.node)
  local available_width = node_width.resolve(area.width, context_dto.mod_config)
    - capture_dto.start_col
  local content_width = table_column_fitter.content_budget(
    column_count,
    context_dto.mod_config.cell_padding,
    available_width
  )
  return math.max(1, math.floor(content_width / math.max(1, column_count)))
end

---@param context_dto TableContextDto
---@param capture_dto CaptureDto
---@return fun(): TableCellLimitsProps
function table_pictures.limits(context_dto, capture_dto)
  ---@type TableCellLimitsProps?
  local limits = nil
  return function()
    if not limits then
      local area = shared_text_area.resolve(context_dto)
      limits = {
        max_columns = measure_max_columns(context_dto, capture_dto, area),
        max_rows = picture_request.max_rows(area, SURROUNDING_BORDER_ROWS),
      }
    end
    return limits
  end
end

---@param context_dto TableContextDto
---@param resolve_limits fun(): TableCellLimitsProps
---@return TablePictureLoaderProps
function table_pictures.loader(context_dto, resolve_limits)
  return function(cell_text)
    local request = table_cell_picture.parse(cell_text)
    if not request then return nil end
    if image_source.is_for_other_theme(request.src) then return nil, true end
    local limits = resolve_limits()
    local art, picture = picture_request.load(
      context_dto.buf,
      request,
      limits.max_columns,
      limits.max_rows
    )
    if not art or art.columns > limits.max_columns then return nil end
    return table_cell_picture.from_art(art, picture)
  end
end

---@param context_dto TableContextDto
---@param row integer
function table_pictures.claim(context_dto, row)
  if not image_service.is_available() then return end
  inlaid_picture_registry.add(
    context_dto.buf,
    row,
    0,
    #context_dto.line_at(row)
  )
end

---@param row_dto TableRowDto
---@return boolean
function table_pictures.has_any(row_dto)
  for _, cell_dto in ipairs(row_dto.cells) do
    if cell_dto.picture or cell_dto.inline_pictures then return true end
  end
  return false
end

---@param row_dto TableRowDto
---@param table_dto TableDto
---@param column_widths integer[]
---@param cell_padding integer
---@param hides_source boolean
---@return TableLinePictureProps[]
function table_pictures.locate(
  row_dto,
  table_dto,
  column_widths,
  cell_padding,
  hides_source
)
  ---@type TableLinePictureProps[]
  local pictures = {}
  local col = table_dto.left_col + BORDER_WIDTH
  for column_index, column_width in ipairs(column_widths) do
    local cell_dto = row_dto.cells[column_index]
    local fitted_dto = cell_dto
      and table_cell_builder.fit(cell_dto, column_width)
    if cell_dto and fitted_dto then
      local text_col = col
        + cell_padding
        + table_row_builder.leading_width(
          fitted_dto,
          table_dto.alignments[column_index],
          column_width
        )
      ---@param image_id integer
      ---@param col_offset integer
      ---@param picture? PlacedPictureProps
      local function add(image_id, col_offset, picture)
        pictures[#pictures + 1] = {
          col_offset = text_col + col_offset,
          image_id = image_id,
          picture = picture,
          source = {
            row = row_dto.row,
            start_col = cell_dto.start_col or 0,
            end_col = cell_dto.end_col or 0,
          },
          hides_source = hides_source,
        }
      end
      local cell_picture = fitted_dto.picture
      if cell_picture then
        add(cell_picture.image_id, 0, cell_picture.picture)
      end
      for _, inline in ipairs(fitted_dto.inline_pictures or {}) do
        add(inline.image_id, inline.col_offset)
      end
    end
    col = col + column_width + cell_padding * 2 + BORDER_WIDTH
  end
  return pictures
end

---@param buf integer
---@param plan_dto TableLinePlanProps
---@param pictures_by_line TablePicturesByLineProps
function table_pictures.place(buf, plan_dto, pictures_by_line)
  ---@param anchor_row integer
  ---@param line TableVirtualLineProps?
  ---@param row_offset integer
  local function add(anchor_row, line, row_offset)
    for _, line_picture in ipairs(line and pictures_by_line[line] or {}) do
      image_placement_registry.add(buf, {
        row = anchor_row,
        col = 0,
        col_offset = line_picture.col_offset,
        is_window_anchored = true,
        row_offset = row_offset,
        image_id = line_picture.image_id,
        hides_source = line_picture.hides_source or nil,
        source = line_picture.source,
        picture = line_picture.picture,
      })
    end
  end
  for _, anchor_dto in ipairs(plan_dto.anchors) do
    add(anchor_dto.row, anchor_dto.overlay_line, 0)
    for index, line in ipairs(anchor_dto.lines_below) do
      add(anchor_dto.row, line, index)
    end
    for index, line in ipairs(anchor_dto.lines_above) do
      add(anchor_dto.row, line, index - #anchor_dto.lines_above - 1)
    end
  end
end

return table_pictures
