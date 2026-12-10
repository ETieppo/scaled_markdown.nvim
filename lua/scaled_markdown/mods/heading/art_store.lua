---@class heading_art_store
local art_store = {}

---@type table<integer, table<integer, TextArtProps>>
local art_by_row_by_buffer = {}

---@param buf integer
---@param row integer
---@param text_art_dto TextArtProps
function art_store.remember(buf, row, text_art_dto)
  local art_by_row = art_by_row_by_buffer[buf] or {}
  art_by_row[row] = text_art_dto
  art_by_row_by_buffer[buf] = art_by_row
end

---@param buf integer
---@param row integer
---@return TextArtProps?
function art_store.recall(buf, row)
  local art_by_row = art_by_row_by_buffer[buf]
  return art_by_row and art_by_row[row]
end

---@param buf integer
---@param row integer
function art_store.forget(buf, row)
  local art_by_row = art_by_row_by_buffer[buf]
  if art_by_row then art_by_row[row] = nil end
end

---@param buf integer
function art_store.release(buf) art_by_row_by_buffer[buf] = nil end

return art_store
