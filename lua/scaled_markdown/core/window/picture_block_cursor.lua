local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local picture_scroll = require 'scaled_markdown.core.image.picture_scroll'
local window_cursor = require 'scaled_markdown.core.window.window_cursor'

local NORMAL_MODE = 'n'

---@class picture_block_cursor
local picture_block_cursor = {}

---@type table<integer, integer>
local previous_row_by_window = {}

---@param buf integer
---@param row integer
---@return ImagePlacementProps? placement
---@return boolean is_below
local function find_block_hiding(buf, row)
  for _, placement in ipairs(image_placement_registry.list(buf)) do
    local hidden_from_row = placement.hidden_from_row
    if hidden_from_row and row >= hidden_from_row and row < placement.row then
      return placement, false
    end
    local hidden_until_row = placement.hidden_until_row
    if hidden_until_row and row > placement.row and row <= hidden_until_row then
      return placement, true
    end
  end
  return nil, false
end

---@param buf integer
---@param placement ImagePlacementProps
---@param is_below boolean
---@param previous_row integer?
---@return integer
local function resolve_target_row(buf, placement, is_below, previous_row)
  if previous_row ~= placement.row then return placement.row end
  if is_below then
    local next_row = placement.hidden_until_row + 1
    local has_next_row = next_row < vim.api.nvim_buf_line_count(buf)
    return has_next_row and next_row or placement.row
  end
  local hidden_from_row = placement.hidden_from_row --[[@as integer]]
  return hidden_from_row > 0 and hidden_from_row - 1 or placement.row
end

---@param buf integer
function picture_block_cursor.on_cursor_moved(buf)
  local cursor = window_cursor.find_current(buf)
  if not cursor then return end
  local win, row = cursor.win, cursor.row
  local previous_row = previous_row_by_window[win]
  previous_row_by_window[win] = row
  if vim.api.nvim_get_mode().mode ~= NORMAL_MODE then return end
  local placement, is_below = find_block_hiding(buf, row)
  if not placement then return end
  local target_row = resolve_target_row(buf, placement, is_below, previous_row)
  previous_row_by_window[win] = target_row
  picture_scroll.move_cursor(win, target_row + 1)
end

---@param win integer
function picture_block_cursor.release(win) previous_row_by_window[win] = nil end

return picture_block_cursor
