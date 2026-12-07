local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'

local CONCEALCURSOR_OPTION = 'concealcursor'
local NORMAL_MODE_FLAG = 'n'
local PICTURE_LINE_MODES = 'nvc'

---@class picture_line_conceal
local picture_line_conceal = {}

---@type table<integer, string>
local saved_modes_by_window = {}

---@param win integer
---@param modes string
local function set_modes(win, modes)
  vim.api.nvim_set_option_value(
    CONCEALCURSOR_OPTION,
    modes,
    { scope = 'local', win = win }
  )
end

---@param buf integer
---@param row integer
---@return boolean
local function is_hidden_by_picture(buf, row)
  for _, placement in ipairs(image_placement_registry.list(buf)) do
    if placement.row == row and placement.hides_source then return true end
  end
  return false
end

---@param win integer
function picture_line_conceal.release(win)
  local saved_modes = saved_modes_by_window[win]
  saved_modes_by_window[win] = nil
  if saved_modes and vim.api.nvim_win_is_valid(win) then
    set_modes(win, saved_modes)
  end
end

---@param buf integer
function picture_line_conceal.update(buf)
  local win = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_get_buf(win) ~= buf then return end
  local row = vim.api.nvim_win_get_cursor(win)[1] - 1
  if not is_hidden_by_picture(buf, row) then
    picture_line_conceal.release(win)
    return
  end
  local modes = vim.wo[win].concealcursor
  if modes:find(NORMAL_MODE_FLAG, 1, true) then return end
  saved_modes_by_window[win] = modes
  set_modes(win, PICTURE_LINE_MODES)
end

return picture_line_conceal
