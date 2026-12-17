---@class DrawnRangeProps
---@field start_col integer
---@field end_col integer

---@class inlaid_picture_registry
local inlaid_picture_registry = {}

---@type table<integer, table<integer, DrawnRangeProps[]>>
local ranges_by_buffer = {}

---@param buf integer
function inlaid_picture_registry.clear(buf) ranges_by_buffer[buf] = nil end

---@param buf integer
---@param row integer
---@param start_col integer
---@param end_col? integer
function inlaid_picture_registry.add(buf, row, start_col, end_col)
  local ranges_by_row = ranges_by_buffer[buf] or {}
  ranges_by_buffer[buf] = ranges_by_row
  local ranges = ranges_by_row[row] or {}
  ranges_by_row[row] = ranges
  ranges[#ranges + 1] =
    { start_col = start_col, end_col = end_col or start_col + 1 }
end

---@param buf integer
---@param row integer
---@param col integer
---@return boolean
function inlaid_picture_registry.includes(buf, row, col)
  local ranges = (ranges_by_buffer[buf] or {})[row] or {}
  for _, range in ipairs(ranges) do
    if col >= range.start_col and col < range.end_col then return true end
  end
  return false
end

return inlaid_picture_registry
