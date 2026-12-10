local STRING_TERMINATOR = '\27\\'
local SAVE_CURSOR = '\0277'
local RESTORE_CURSOR = '\0278'
local CURSOR_POSITION_FORMAT = '\27[%d;%dH'
local CURSOR_DOWN_FORMAT = '\27[%dB'
local CURSOR_RIGHT_FORMAT = '\27[%dC'

---@class terminal_escape
---@field STRING_TERMINATOR string
---@field SAVE_CURSOR string
---@field RESTORE_CURSOR string
local terminal_escape = {
  STRING_TERMINATOR = STRING_TERMINATOR,
  SAVE_CURSOR = SAVE_CURSOR,
  RESTORE_CURSOR = RESTORE_CURSOR,
}

---@param row integer
---@param col integer
---@return string
function terminal_escape.move_cursor_to(row, col)
  return CURSOR_POSITION_FORMAT:format(row, col)
end

---@param count integer
---@return string
function terminal_escape.move_cursor_down(count)
  return count > 0 and CURSOR_DOWN_FORMAT:format(count) or ''
end

---@param count integer
---@return string
function terminal_escape.move_cursor_right(count)
  return count > 0 and CURSOR_RIGHT_FORMAT:format(count) or ''
end

return terminal_escape
