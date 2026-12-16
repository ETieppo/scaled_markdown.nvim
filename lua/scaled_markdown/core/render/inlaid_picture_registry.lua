local POSITION_KEY_FORMAT = '%d:%d'

---@class inlaid_picture_registry
local inlaid_picture_registry = {}

---@type table<integer, table<string, boolean>>
local positions_by_buffer = {}

---@param buf integer
function inlaid_picture_registry.clear(buf) positions_by_buffer[buf] = nil end

---@param buf integer
---@param row integer
---@param col integer
function inlaid_picture_registry.add(buf, row, col)
  local positions = positions_by_buffer[buf] or {}
  positions[POSITION_KEY_FORMAT:format(row, col)] = true
  positions_by_buffer[buf] = positions
end

---@param buf integer
---@param row integer
---@param col integer
---@return boolean
function inlaid_picture_registry.includes(buf, row, col)
  local positions = positions_by_buffer[buf]
  return positions ~= nil
    and positions[POSITION_KEY_FORMAT:format(row, col)] == true
end

return inlaid_picture_registry
