local text_line_layout = require 'scaled_markdown.core.layout.text_line_layout'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local WORD_PATTERN = '%S+'
local WORD_SEPARATOR = ' '

---@alias TextMeasureProps fun(text: string): number

---@class text_word_wrapper
local text_word_wrapper = {}

---@param word string
---@param max_width number
---@param measure TextMeasureProps
---@return string[]
local function split_oversized_word(word, max_width, measure)
  ---@type string[]
  local pieces = {}
  local current_piece = ''
  for _, character in ipairs(utf8_text.split_characters(word)) do
    local candidate = current_piece .. character
    if current_piece ~= '' and measure(candidate) > max_width then
      pieces[#pieces + 1] = current_piece
      current_piece = character
    else
      current_piece = candidate
    end
  end
  if current_piece ~= '' then pieces[#pieces + 1] = current_piece end
  return pieces
end

---@param text string
---@return string[]
local function collect_words(text)
  ---@type string[]
  local words = {}
  for word in text:gmatch(WORD_PATTERN) do
    words[#words + 1] = word
  end
  return words
end

---@param words string[]
---@param max_width number
---@param measure TextMeasureProps
---@return string[]
local function split_oversized_words(words, max_width, measure)
  ---@type string[]
  local fitting_words = {}
  for _, word in ipairs(words) do
    if measure(word) > max_width then
      vim.list_extend(
        fitting_words,
        split_oversized_word(word, max_width, measure)
      )
    else
      fitting_words[#fitting_words + 1] = word
    end
  end
  return fitting_words
end

---@param words string[]
---@param max_width number
---@param measure TextMeasureProps
---@return string[]
local function pack_words(words, max_width, measure)
  ---@type string[]
  local lines = {}
  local current_line = ''
  for _, word in ipairs(words) do
    local candidate = current_line == '' and word
      or current_line .. WORD_SEPARATOR .. word
    if current_line ~= '' and measure(candidate) > max_width then
      lines[#lines + 1] = current_line
      current_line = word
    else
      current_line = candidate
    end
  end
  if current_line ~= '' then lines[#lines + 1] = current_line end
  return lines
end

---@param text string
---@param max_width number
---@param measure TextMeasureProps
---@return string[]
local function wrap_measured(text, max_width, measure)
  return pack_words(
    split_oversized_words(collect_words(text), max_width, measure),
    max_width,
    measure
  )
end

---@param face FontFaceProps
---@param text string
---@param max_width number
---@return string[]
function text_word_wrapper.wrap(face, text, max_width)
  return wrap_measured(
    text,
    max_width,
    function(candidate)
      return text_line_layout.layout(face, candidate).advance_width
    end
  )
end

---@param text string
---@param max_width integer
---@return string[]
function text_word_wrapper.wrap_display_width(text, max_width)
  return wrap_measured(text, max_width, utf8_text.display_width)
end

---@param text string
---@param max_width number
---@param measure TextMeasureProps
---@return string[]
function text_word_wrapper.wrap_whole_words(text, max_width, measure)
  return pack_words(collect_words(text), max_width, measure)
end

return text_word_wrapper
