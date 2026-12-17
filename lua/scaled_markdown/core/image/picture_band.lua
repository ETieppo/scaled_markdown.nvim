local window_cursor = require 'scaled_markdown.core.window.window_cursor'

local BAND_HIGHLIGHT = 'CursorLine'
local NO_HIGHLIGHT = ''
local LINE_FLAG = 'line'
local BOTH_FLAG = 'both'

---@class picture_band
local picture_band = {}

---@param win integer
---@return boolean
local function shows_cursor_line(win)
  if not vim.wo[win].cursorline then return false end
  local flags = vim.wo[win].cursorlineopt
  return flags:find(LINE_FLAG, 1, true) ~= nil
    or flags:find(BOTH_FLAG, 1, true) ~= nil
end

---@param win integer
---@param row integer
---@return boolean
function picture_band.is_on(win, row)
  return shows_cursor_line(win) and window_cursor.row(win) == row
end

---@param win integer
---@param prefix_line [string, string][]
---@param cover_width integer
---@return [string, string][]
function picture_band.build_line(win, prefix_line, cover_width)
  ---@type [string, string][]
  local line = vim.list_extend({}, prefix_line)
  line[#line + 1] = { string.rep(' ', cover_width), NO_HIGHLIGHT }
  line[#line + 1] =
    { string.rep(' ', vim.api.nvim_win_get_width(win)), BAND_HIGHLIGHT }
  return line
end

---@param win integer
---@param lines [string, string][][]
---@param cover_width integer
---@return [string, string][][]
function picture_band.add_to_lines(win, lines, cover_width)
  return vim.tbl_map(
    ---@param line [string, string][]
    ---@return [string, string][]
    function(line) return picture_band.build_line(win, line, cover_width) end,
    lines
  )
end

return picture_band
