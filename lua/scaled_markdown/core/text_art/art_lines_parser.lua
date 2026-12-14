local edge_trim = require 'scaled_markdown.core.collection.edge_trim'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local LINE_SEPARATOR = '\n'

---@class art_lines_parser
local art_lines_parser = {}

---@param stdout? string
---@return string[]
function art_lines_parser.split_lines(stdout)
  local lines = vim.split(stdout or '', LINE_SEPARATOR, { plain = true })
  if lines[#lines] == '' then table.remove(lines) end
  return lines
end

---@param lines string[]
---@return string[]
function art_lines_parser.trim_blank_edges(lines)
  return edge_trim.trim(lines, utf8_text.is_blank)
end

---@param lines string[]
---@return TextArtProps?
function art_lines_parser.to_result(lines)
  return #lines > 0 and { lines = lines } or nil
end

return art_lines_parser
