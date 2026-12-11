local picture_layout = require 'scaled_markdown.core.image.picture_layout'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_scroll = require 'scaled_markdown.core.image.picture_scroll'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local window_cursor = require 'scaled_markdown.core.window.window_cursor'

---@class picture_view
local picture_view = {}

---@param place PicturePlaceProps
---@param columns integer
---@return PictureLayoutProps
local function build_shown(place, columns)
  local buf, path = place.context_dto.buf, place.block.source.path
  local left_column =
    picture_pan.resolve(buf, path, columns - place.room_columns)
  return picture_layout.build(place, columns, left_column)
end

---@param place PicturePlaceProps
---@param from_columns integer
---@param columns integer
---@return integer left_column
local function rescale_pan(place, from_columns, columns)
  return picture_pan.rescale(
    place.context_dto.buf,
    place.block.source.path,
    columns / from_columns,
    place.room_columns,
    columns - place.room_columns
  )
end

---@param rows integer[]
---@param row integer
---@return integer?
local function find_index(rows, row)
  for index, part_row in ipairs(rows) do
    if part_row == row then return index end
  end
  return nil
end

---@param place PicturePlaceProps
---@param from_layout PictureLayoutProps
---@param layout PictureLayoutProps
local function follow_cursor(place, from_layout, layout)
  local win = place.context_dto.win
  if win ~= vim.api.nvim_get_current_win() then return end
  local row = window_cursor.row(win)
  local from_rows = picture_layout.list_rows(place, from_layout)
  local index = find_index(from_rows, row)
  if not index then return end
  local rows = picture_layout.list_rows(place, layout)
  local middle = (index - 0.5) / #from_rows
  local target_row = rows[math.max(1, math.ceil(middle * #rows))]
  if target_row == row then return end
  vim.schedule(function()
    if vim.api.nvim_get_current_win() ~= win then return end
    picture_scroll.move_cursor(win, target_row + 1)
  end)
end

---@param place PicturePlaceProps
---@param from_columns integer
---@param columns integer
---@return boolean is_shown
local function try_zoom(place, from_columns, columns)
  local buf, path = place.context_dto.buf, place.block.source.path
  local left_column = rescale_pan(place, from_columns, columns)
  local layout = picture_layout.build(place, columns, left_column)
  if not picture_layout.prepare(place, layout) then return false end
  follow_cursor(place, build_shown(place, from_columns), layout)
  picture_pan.set(buf, path, left_column)
  return true
end

---@param place PicturePlaceProps
---@return PictureLayoutProps
function picture_view.resolve(place)
  local own_columns = place.own_columns
  if not own_columns then return picture_layout.build(place) end
  local buf, block = place.context_dto.buf, place.block
  local path = block.source.path
  local columns = picture_zoom.resolve(
    buf,
    path,
    own_columns,
    place.room_columns,
    block.starts_fitted == true
  )
  local shown_columns = picture_zoom.shown_columns(buf, path)
  if shown_columns and shown_columns ~= columns then
    if not try_zoom(place, shown_columns, columns) then
      return build_shown(place, shown_columns)
    end
  end
  picture_zoom.mark_shown(buf, path, columns)
  return build_shown(place, columns)
end

---@param place PicturePlaceProps
---@param layout PictureLayoutProps
function picture_view.prepare_nearby(place, layout)
  local pan = layout.pan
  if not place.own_columns then return end
  local buf, path = place.context_dto.buf, place.block.source.path
  local columns = picture_zoom.shown_columns(buf, path)
  if not columns then return end
  for _, left_column in ipairs(pan and picture_pan.list_nearby(buf, path) or {}) do
    picture_layout.prepare(
      place,
      picture_layout.build(place, columns, left_column)
    )
  end
  for _, steps in ipairs(picture_zoom.NEARBY_STEPS) do
    local zoomed_columns = picture_zoom.columns_after(buf, path, steps)
    if zoomed_columns and zoomed_columns ~= columns then
      local left_column = rescale_pan(place, columns, zoomed_columns)
      picture_layout.prepare(
        place,
        picture_layout.build(place, zoomed_columns, left_column)
      )
    end
  end
end

return picture_view
