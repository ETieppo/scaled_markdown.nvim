local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class virtual_text_chunks
---@field BLANK_LINE [string, string][]
local virtual_text_chunks = { BLANK_LINE = {} }

---@param chunks [string, string|string[]][]
---@param text string
---@param highlight_group string|string[]
function virtual_text_chunks.append(chunks, text, highlight_group)
  local last_chunk = chunks[#chunks]
  if last_chunk and vim.deep_equal(last_chunk[2], highlight_group) then
    last_chunk[1] = last_chunk[1] .. text
    return
  end
  chunks[#chunks + 1] = { text, highlight_group }
end

---@param lines [string, string|string[]][][]
---@param width integer
---@return [string, string|string[]][][]
function virtual_text_chunks.indent_lines(lines, width)
  local indent_chunk = virtual_text_chunks.padding(width)
  ---@type [string, string|string[]][][]
  local indented_lines = {}
  for line_index, line_chunks in ipairs(lines) do
    indented_lines[line_index] = { indent_chunk, unpack(line_chunks) }
  end
  return indented_lines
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

---@param text string
---@return [string, string]
function virtual_text_chunks.padding_text(text)
  return { text, CORE_CONSTANTS.PADDING_HIGHLIGHT }
end

---@param width integer
---@return [string, string]
function virtual_text_chunks.padding(width)
  return virtual_text_chunks.padding_text((' '):rep(width))
end

---@param chunks [string, string][]
---@param width integer
---@return [string, string][]
function virtual_text_chunks.append_padding(chunks, width)
  if width > 0 then chunks[#chunks + 1] = virtual_text_chunks.padding(width) end
  return chunks
end

---@param line_chunks [string, string][]
---@param count integer
---@return [string, string][][]
function virtual_text_chunks.repeat_line(line_chunks, count)
  ---@type [string, string][][]
  local lines = {}
  for line_index = 1, count do
    lines[line_index] = line_chunks
  end
  return lines
end

return virtual_text_chunks
