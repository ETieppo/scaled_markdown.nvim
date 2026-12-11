---@class window_cursor
local window_cursor = {}

---@param win integer
---@return integer
function window_cursor.row(win) return vim.api.nvim_win_get_cursor(win)[1] - 1 end

---@param buf integer
---@return WindowCursorProps?
function window_cursor.find_current(buf)
  local win = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_get_buf(win) ~= buf then return nil end
  return { win = win, row = window_cursor.row(win) }
end

return window_cursor
