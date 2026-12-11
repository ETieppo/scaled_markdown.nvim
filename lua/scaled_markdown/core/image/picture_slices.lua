local image_block = require 'scaled_markdown.core.image.image_block'
local image_size = require 'scaled_markdown.core.image.image_size'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local png_size = require 'scaled_markdown.core.image.png_size'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

local TARGET_ROWS = 16

---@class PictureSlicePlanProps
---@field picture_width integer
---@field picture_height integer
---@field columns integer
---@field cell_size CellSizeProps
---@field max_rows integer
---@field first_row integer
---@field anchor_rows integer[]

---@class PictureSliceProps
---@field first_row integer
---@field last_row integer
---@field slice ImageSliceProps

---@class picture_slices
local picture_slices = {}

---@param plan PictureSlicePlanProps
---@return integer
local function count_rows(plan)
  local width = plan.columns * plan.cell_size.width
  local height =
    number_rounding.round(plan.picture_height * width / plan.picture_width)
  return math.ceil(math.max(1, height) / plan.cell_size.height)
end

---@param plan PictureSlicePlanProps
---@return PictureSliceProps[]?
function picture_slices.plan(plan)
  local total_rows = count_rows(plan)
  local anchor_count = #plan.anchor_rows
  if total_rows <= plan.max_rows or anchor_count < 2 then return nil end
  local slice_rows = math.max(
    math.min(TARGET_ROWS, plan.max_rows),
    math.ceil(total_rows / anchor_count)
  )
  if slice_rows > plan.max_rows then return nil end
  local count = math.ceil(total_rows / slice_rows)
  slice_rows = math.ceil(total_rows / count)
  ---@type PictureSliceProps[]
  local slices = {}
  local first_row = plan.first_row
  for index = 1, count do
    local last_row = plan.anchor_rows[anchor_count - count + index]
    local top_row = (index - 1) * slice_rows
    slices[index] = {
      first_row = first_row,
      last_row = last_row,
      slice = {
        top_row = top_row,
        rows = math.min(slice_rows, total_rows - top_row),
      },
    }
    first_row = last_row + 1
  end
  return slices
end

---@param context_dto RenderContextProps<MaxWidthProps>
---@param block PictureBlockProps
---@param start_col integer
---@param anchor_rows integer[]
---@param pan ImagePanProps?
---@return PictureSliceProps[]?
function picture_slices.resolve(context_dto, block, start_col, anchor_rows, pan)
  if not block.width or #anchor_rows < 2 then return nil end
  local picture_width, picture_height = png_size.read(block.source.path)
  if not picture_width or not picture_height or picture_width == 0 then
    return nil
  end
  local limits =
    image_block.limits(context_dto, anchor_rows[#anchor_rows], start_col)
  local columns = image_size.parse_width(block.width, limits.max_columns)
  if not columns then return nil end
  return picture_slices.plan {
    picture_width = picture_width,
    picture_height = picture_height,
    columns = pan and pan.full_columns or math.min(columns, limits.max_columns),
    cell_size = terminal_cell_size.resolve(),
    max_rows = limits.max_rows,
    first_row = block.first_row,
    anchor_rows = anchor_rows,
  }
end

return picture_slices
