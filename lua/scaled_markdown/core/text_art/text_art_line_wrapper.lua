local text_word_wrapper =
  require 'scaled_markdown.core.layout.text_word_wrapper'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class text_art_line_wrapper
local text_art_line_wrapper = {}

---@param text string
---@param rendered_width integer
---@param available_width integer
---@return string[]
function text_art_line_wrapper.wrap(text, rendered_width, available_width)
  local columns_per_character = rendered_width
    / math.max(1, utf8_text.display_width(text))
  return text_word_wrapper.wrap_whole_words(
    text,
    available_width,
    function(candidate)
      return utf8_text.display_width(candidate) * columns_per_character
    end
  )
end

return text_art_line_wrapper
