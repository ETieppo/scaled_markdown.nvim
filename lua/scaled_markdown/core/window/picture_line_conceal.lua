local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local window_cursor = require 'scaled_markdown.core.window.window_cursor'
local window_option_guard =
  require 'scaled_markdown.core.window.window_option_guard'

local CONCEALCURSOR_OPTION = 'concealcursor'
local NORMAL_MODE_FLAG = 'n'
local PICTURE_LINE_MODES = 'nvc'

---@class picture_line_conceal
local picture_line_conceal = {}

---@type table<integer, string>
local saved_modes_by_window = {}

---@param buf integer
---@param row integer
---@return boolean
local function is_hidden_by_picture(buf, row)
  for _, placement in ipairs(image_placement_registry.list_written_on(buf, row)) do
    if placement.hides_source then return true end
  end
  return false
end

---@param win integer
function picture_line_conceal.release(win)
  local saved_modes = saved_modes_by_window[win]
  saved_modes_by_window[win] = nil
  if saved_modes and vim.api.nvim_win_is_valid(win) then
    window_option_guard.set_local(win, CONCEALCURSOR_OPTION, saved_modes)
  end
end

---@param buf integer
function picture_line_conceal.update(buf)
  local cursor = window_cursor.find_current(buf)
  if not cursor then return end
  local win, row = cursor.win, cursor.row
  if not is_hidden_by_picture(buf, row) then
    picture_line_conceal.release(win)
    return
  end
  local modes = vim.wo[win].concealcursor
  if modes:find(NORMAL_MODE_FLAG, 1, true) then return end
  saved_modes_by_window[win] = modes
  window_option_guard.set_local(win, CONCEALCURSOR_OPTION, PICTURE_LINE_MODES)
end

return picture_line_conceal
