local window_cursor = require 'scaled_markdown.core.window.window_cursor'

---@type table<string, boolean>
local VISUAL_MODES = { v = true, V = true, ['\22'] = true }
local EDITING_MODE_PATTERN = '^n?[iR]'

---@class reveal_range
local reveal_range = {}

---@param revealed_rows table<integer, boolean>
---@param first_row integer
---@param last_row integer
local function add_rows(revealed_rows, first_row, last_row)
  for row = math.min(first_row, last_row), math.max(first_row, last_row) do
    revealed_rows[row] = true
  end
end

---@param win integer
---@param reveal_config RevealProps
---@return table<integer, boolean>
function reveal_range.collect_revealed_rows(win, reveal_config)
  ---@type table<integer, boolean>
  local revealed_rows = {}
  local cursor_row = window_cursor.row(win)
  if reveal_config.cursor_line then revealed_rows[cursor_row] = true end
  local is_current_window = vim.api.nvim_get_current_win() == win
  local current_mode = vim.api.nvim_get_mode().mode:sub(1, 1)
  if
    reveal_config.visual_selection
    and is_current_window
    and VISUAL_MODES[current_mode]
  then
    add_rows(revealed_rows, vim.fn.line 'v' - 1, cursor_row)
  end
  return revealed_rows
end

---@param win integer
---@return table<integer, boolean>
function reveal_range.collect_edited_rows(win)
  if vim.api.nvim_get_current_win() ~= win then return {} end
  if not vim.api.nvim_get_mode().mode:match(EDITING_MODE_PATTERN) then
    return {}
  end
  return { [window_cursor.row(win)] = true }
end

return reveal_range
