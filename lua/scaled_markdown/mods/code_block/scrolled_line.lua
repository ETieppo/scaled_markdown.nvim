local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local TAB = '\t'

---@class CodeBlockHiddenRangeProps
---@field start_col integer
---@field end_col integer

---@class CodeBlockLinePaddingProps
---@field col integer
---@field width integer

---@class CodeBlockLineClipProps
---@field hidden_ranges CodeBlockHiddenRangeProps[]
---@field paddings CodeBlockLinePaddingProps[]

---@class scrolled_line
local scrolled_line = {}

---@param column integer
---@param tabstop integer
---@return integer
local function measure_tab(column, tabstop) return tabstop - column % tabstop end

---@param character string
---@param column integer
---@param tabstop integer
---@return integer
local function measure_character(character, column, tabstop)
  if character == TAB then return measure_tab(column, tabstop) end
  return utf8_text.display_width(character)
end

---@param hidden_ranges CodeBlockHiddenRangeProps[]
---@param start_col integer
---@param end_col integer
---@param is_joinable boolean
local function hide(hidden_ranges, start_col, end_col, is_joinable)
  local last_range = hidden_ranges[#hidden_ranges]
  if is_joinable and last_range and last_range.end_col == start_col then
    last_range.end_col = end_col
    return
  end
  hidden_ranges[#hidden_ranges + 1] =
    { start_col = start_col, end_col = end_col }
end

---@param text string
---@param tabstop integer
---@return integer
function scrolled_line.measure(text, tabstop)
  local column = 0
  for index, segment in ipairs(vim.split(text, TAB, { plain = true })) do
    if index > 1 then column = column + measure_tab(column, tabstop) end
    column = column + utf8_text.display_width(segment)
  end
  return column
end

---@param text string
---@param offset integer
---@param width integer
---@param tabstop integer
---@return CodeBlockLineClipProps
function scrolled_line.clip(text, offset, width, tabstop)
  ---@type CodeBlockLineClipProps
  local clip = { hidden_ranges = {}, paddings = {} }
  local shown_end = offset + width
  local column, col = 0, 0
  local is_previous_hidden_whole = false
  for _, character in ipairs(utf8_text.split_characters(text)) do
    if column >= shown_end then
      hide(clip.hidden_ranges, col, #text, is_previous_hidden_whole)
      break
    end
    local character_end = column + measure_character(character, column, tabstop)
    local is_inside = column >= offset and character_end <= shown_end
    if not is_inside or character == TAB then
      local padding_width = math.min(character_end, shown_end)
        - math.max(column, offset)
      local is_hidden_whole = padding_width <= 0
      hide(
        clip.hidden_ranges,
        col,
        col + #character,
        is_hidden_whole and is_previous_hidden_whole
      )
      if not is_hidden_whole then
        clip.paddings[#clip.paddings + 1] = { col = col, width = padding_width }
      end
      is_previous_hidden_whole = is_hidden_whole
    else
      is_previous_hidden_whole = false
    end
    column, col = character_end, col + #character
  end
  return clip
end

return scrolled_line
