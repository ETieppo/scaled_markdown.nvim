local captured_integers = require 'scaled_markdown.core.text.captured_integers'

local RASTER_PATTERN = '^\27P[%d;]*q"%d+;%d+;(%d+);(%d+)()'

---@class sixel_header
local sixel_header = {}

---@param payload string
---@return integer? width
---@return integer? height
---@return integer? header_end
function sixel_header.read(payload)
  return captured_integers.read(payload, RASTER_PATTERN)
end

return sixel_header
