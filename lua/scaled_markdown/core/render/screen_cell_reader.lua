local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'

local CELL_SEPARATOR = ','
local ROW_SEPARATOR = ';'

---@class ScreenCellsProps
---@field inside string
---@field left string[]
---@field right string[]

---@class screen_cell_reader
local screen_cell_reader = {}

---@param row integer
---@param first_col integer
---@param last_col integer
---@return string
local function read_cells(row, first_col, last_col)
  ---@type integer[]
  local cells = {}
  for col = first_col, last_col do
    cells[#cells + 1] = vim.fn.screenchar(row, col)
    cells[#cells + 1] = vim.fn.screenattr(row, col)
  end
  return table.concat(cells, CELL_SEPARATOR)
end

---@param screen_placement ScreenImagePlacementProps
---@return ScreenCellsProps
function screen_cell_reader.read(screen_placement)
  ---@type ScreenCellsProps
  local cells = { inside = '', left = {}, right = {} }
  local image = graphics_image_registry.positioned(screen_placement.image_id)
  if not image then return cells end
  local row_count = screen_placement.strip and 1 or image.rows
  local first_row = screen_placement.screen_row
  local first_col = screen_placement.screen_col
  local last_col = first_col + image.columns - 1
  ---@type string[]
  local inside = {}
  for index = 1, row_count do
    local row = first_row + index - 1
    inside[index] = index == 1 and read_cells(row, first_col, last_col)
      or read_cells(row, first_col, first_col)
    cells.left[index] = read_cells(row, 1, first_col - 1)
    cells.right[index] = read_cells(row, last_col + 1, vim.o.columns)
  end
  cells.inside = table.concat(inside, ROW_SEPARATOR)
  return cells
end

---@param before ScreenCellsProps?
---@param after ScreenCellsProps
---@return boolean
function screen_cell_reader.is_overwritten(before, after)
  if not before or before.inside ~= after.inside then return true end
  for index, left in ipairs(after.left) do
    if
      left ~= before.left[index]
      and after.right[index] ~= before.right[index]
    then
      return true
    end
  end
  return false
end

return screen_cell_reader
