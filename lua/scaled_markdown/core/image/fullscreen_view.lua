local number_range = require 'scaled_markdown.core.math.number_range'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'

local LARGEST_SCALE = 4
local FITTED_LEVEL = 0

---@class FullscreenViewProps
---@field level integer
---@field left_column integer
---@field top_row integer
---@field fit_columns? integer
---@field fit_rows? integer
---@field native_columns? integer

---@class FullscreenFrameProps
---@field width_columns integer
---@field columns integer
---@field rows integer
---@field pan? ImagePanProps
---@field slice? ImageSliceProps
---@field stretch? ImageStretchProps

---@class ScreenSizeProps
---@field columns integer
---@field rows integer

---@class fullscreen_view
local fullscreen_view = {}

---@return FullscreenViewProps
function fullscreen_view.new()
  return { level = FITTED_LEVEL, left_column = 0, top_row = 0 }
end

---@param view FullscreenViewProps
---@return boolean
function fullscreen_view.is_fitted(view) return view.level == FITTED_LEVEL end

---@param view FullscreenViewProps
---@return integer
local function largest_level(view)
  local fit_columns = view.fit_columns
  if not fit_columns then return FITTED_LEVEL end
  local scale =
    math.max(LARGEST_SCALE, (view.native_columns or 0) / fit_columns)
  return math.ceil(math.log(scale) / math.log(picture_zoom.STEP_RATIO) - 0.01)
end

---@param view FullscreenViewProps
---@return integer columns
---@return integer rows
local function measure(view)
  local scale = picture_zoom.STEP_RATIO ^ view.level
  return number_rounding.round((view.fit_columns or 0) * scale),
    number_rounding.round((view.fit_rows or 0) * scale)
end

---@param view FullscreenViewProps
---@param overrides table<string, integer>
---@param screen ScreenSizeProps
---@return FullscreenViewProps
local function derive(view, overrides, screen)
  ---@type FullscreenViewProps
  local derived = vim.tbl_extend('force', {}, view, overrides)
  local columns, rows = measure(derived)
  derived.left_column =
    number_range.clamp(derived.left_column, 0, columns - screen.columns)
  derived.top_row = number_range.clamp(derived.top_row, 0, rows - screen.rows)
  return derived
end

---@param view FullscreenViewProps
---@param other FullscreenViewProps
---@return boolean
local function is_same(view, other)
  return view.level == other.level
    and view.left_column == other.left_column
    and view.top_row == other.top_row
end

---@param view FullscreenViewProps
---@param steps integer
---@param screen ScreenSizeProps
---@return FullscreenViewProps? zoomed
function fullscreen_view.zoom(view, steps, screen)
  local level =
    number_range.clamp(view.level + steps, FITTED_LEVEL, largest_level(view))
  if level == view.level then return nil end
  local ratio = picture_zoom.STEP_RATIO ^ (level - view.level)
  local columns, rows = measure(view)
  local shown_columns = math.min(columns, screen.columns)
  local shown_rows = math.min(rows, screen.rows)
  local center_column = view.left_column + shown_columns / 2
  local center_row = view.top_row + shown_rows / 2
  return derive(view, {
    level = level,
    left_column = number_rounding.round(
      center_column * ratio - screen.columns / 2
    ),
    top_row = number_rounding.round(center_row * ratio - screen.rows / 2),
  }, screen)
end

---@param view FullscreenViewProps
---@param columns integer
---@param rows integer
---@param screen ScreenSizeProps
---@return FullscreenViewProps? moved
function fullscreen_view.move(view, columns, rows, screen)
  local moved = derive(view, {
    left_column = view.left_column + columns,
    top_row = view.top_row + rows,
  }, screen)
  return not is_same(view, moved) and moved or nil
end

---@param view FullscreenViewProps
---@param screen ScreenSizeProps
---@return FullscreenFrameProps?
function fullscreen_view.frame(view, screen)
  if fullscreen_view.is_fitted(view) or not view.fit_columns then return nil end
  local columns, rows = measure(view)
  ---@type FullscreenFrameProps
  local frame = {
    width_columns = columns,
    columns = screen.columns,
    rows = screen.rows,
  }
  if columns > screen.columns then
    frame.pan = { left_column = view.left_column, full_columns = columns }
  end
  if rows > screen.rows then
    frame.slice = { top_row = view.top_row, rows = screen.rows }
  end
  return frame
end

---@param shown number
---@param ratio number
---@param whole integer
---@return integer
local function measure_part(shown, ratio, whole)
  return number_range.clamp(number_rounding.round(shown / ratio), 1, whole)
end

---@param view FullscreenViewProps
---@param drawn_level integer
---@param screen ScreenSizeProps
---@return FullscreenFrameProps?
function fullscreen_view.preview(view, drawn_level, screen)
  if view.level == drawn_level or not view.fit_columns then return nil end
  local ratio = picture_zoom.STEP_RATIO ^ (view.level - drawn_level)
  local columns, rows = measure(view)
  local drawn_columns, drawn_rows = measure {
    level = drawn_level,
    left_column = 0,
    top_row = 0,
    fit_columns = view.fit_columns,
    fit_rows = view.fit_rows,
  }
  local shown_columns = math.min(columns, screen.columns)
  local shown_rows = math.min(rows, screen.rows)
  local part_columns = measure_part(shown_columns, ratio, drawn_columns)
  local part_rows = measure_part(shown_rows, ratio, drawn_rows)
  ---@type FullscreenFrameProps
  local frame = {
    width_columns = drawn_columns,
    columns = part_columns,
    rows = part_rows,
    stretch = { columns = shown_columns, rows = shown_rows },
  }
  if part_columns < drawn_columns then
    frame.pan = {
      left_column = number_range.clamp(
        number_rounding.round(view.left_column / ratio),
        0,
        drawn_columns - part_columns
      ),
      full_columns = drawn_columns,
    }
  end
  if part_rows < drawn_rows then
    frame.slice = {
      top_row = number_range.clamp(
        number_rounding.round(view.top_row / ratio),
        0,
        drawn_rows - part_rows
      ),
      rows = part_rows,
    }
  end
  return frame
end

return fullscreen_view
