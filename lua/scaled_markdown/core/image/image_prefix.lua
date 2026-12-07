local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@type string[]
local MARKER_PATTERNS = {
  '^%s+',
  '^>',
  '^[-+*]%s+',
  '^%d+[.)]%s+',
  '^%[[ xX]%]%s+',
}

---@class ImageWrapperProps
---@field start_col integer
---@field end_col integer

---@class image_prefix
local image_prefix = {}

---@param line string
---@return integer
function image_prefix.measure(line)
  local length = 0
  local matched_end = nil
  repeat
    matched_end = nil
    local rest = line:sub(length + 1)
    for _, pattern in ipairs(MARKER_PATTERNS) do
      matched_end = matched_end or select(2, rest:find(pattern))
    end
    length = length + (matched_end or 0)
  until not matched_end
  return length
end

---@param line string
---@param wrapper ImageWrapperProps
---@return boolean
function image_prefix.stands_alone(line, wrapper)
  local prefix = line:sub(1, wrapper.start_col)
  local suffix = line:sub(wrapper.end_col + 1)
  return image_prefix.measure(prefix) == #prefix and utf8_text.is_blank(suffix)
end

return image_prefix
