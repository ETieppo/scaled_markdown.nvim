local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class virtual_text_chunks
local virtual_text_chunks = {}

---@param chunks [string, string][]
---@param text string
---@param highlight_group string
function virtual_text_chunks.append(chunks, text, highlight_group)
  local last_chunk = chunks[#chunks]
  if last_chunk and last_chunk[2] == highlight_group then
    last_chunk[1] = last_chunk[1] .. text
    return
  end
  chunks[#chunks + 1] = { text, highlight_group }
end

---@param chunks [string, string][]
---@return integer
function virtual_text_chunks.measure_width(chunks)
  local width = 0
  for _, chunk in ipairs(chunks) do
    width = width + utf8_text.display_width(chunk[1])
  end
  return width
end

return virtual_text_chunks
