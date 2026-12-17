local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class wrapped_line
local wrapped_line = {}

---@param win integer
---@param line string
---@param text_width integer
---@return boolean
function wrapped_line.does_wrap(win, line, text_width)
  return vim.wo[win].wrap and utf8_text.display_width(line) > text_width
end

return wrapped_line
