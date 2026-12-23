---@class PannableBlockProps
---@field key string
---@field first_row integer
---@field last_row integer
---@field keys PanKeysProps

---@class pannable_block
local pannable_block = {}

---@type table<integer, PannableBlockProps[]>
local blocks_by_buffer = {}

---@param buf integer
---@param block PannableBlockProps
function pannable_block.register(buf, block)
  local blocks = blocks_by_buffer[buf] or {}
  blocks_by_buffer[buf] = blocks
  blocks[#blocks + 1] = block
end

---@param buf integer
---@param row integer
---@return PannableBlockProps?
function pannable_block.find(buf, row)
  for _, block in ipairs(blocks_by_buffer[buf] or {}) do
    if row >= block.first_row and row <= block.last_row then return block end
  end
  return nil
end

---@param buf integer
function pannable_block.clear(buf) blocks_by_buffer[buf] = nil end

return pannable_block
