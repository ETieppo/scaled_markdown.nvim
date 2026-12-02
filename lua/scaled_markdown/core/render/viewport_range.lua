local CORE_CONSTANTS = require 'scaled_markdown.core.constants'

---@class viewport_range
local viewport_range = {}

---@param win integer
---@param buf integer
---@return integer
---@return integer
function viewport_range.resolve(win, buf)
  local top_row = vim.fn.line('w0', win) - 1
  local bottom_row = vim.fn.line('w$', win)
  local line_count = vim.api.nvim_buf_line_count(buf)
  local start_row = math.max(0, top_row - CORE_CONSTANTS.VIEWPORT_MARGIN_LINES)
  local end_row =
    math.min(line_count, bottom_row + CORE_CONSTANTS.VIEWPORT_MARGIN_LINES)
  return start_row, end_row
end

return viewport_range
