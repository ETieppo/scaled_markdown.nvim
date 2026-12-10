local RASTER_PATTERN = '^\27P[%d;]*q"%d+;%d+;(%d+);(%d+)()'

---@class sixel_header
local sixel_header = {}

---@param payload string
---@return integer? width
---@return integer? height
---@return integer? header_end
function sixel_header.read(payload)
  local width, height, header_end = payload:match(RASTER_PATTERN)
  return tonumber(width), --[[@as integer?]]
    tonumber(height), --[[@as integer?]]
    header_end --[[@as integer?]]
end

return sixel_header
