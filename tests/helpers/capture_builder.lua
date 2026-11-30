local LANGUAGE_ENUM = require 'scaled_markdown.core.enums.language_enum'
local buffer_factory = require 'helpers.buffer_factory'
local capture_dto_builder =
  require 'scaled_markdown.core.parser.capture_dto_builder'

---@class capture_builder
local capture_builder = {}

---@param lines string[]
---@param query_text string
---@return CaptureProps[]
---@return integer
function capture_builder.from_lines(lines, query_text)
  local buf = buffer_factory.from_lines(lines)
  local root =
    vim.treesitter.get_parser(buf, LANGUAGE_ENUM.MARKDOWN):parse()[1]:root()
  local query = vim.treesitter.query.parse(LANGUAGE_ENUM.MARKDOWN, query_text)
  ---@type CaptureProps[]
  local captures = {}
  for capture_id, node in query:iter_captures(root, buf) do
    captures[#captures + 1] =
      capture_dto_builder.build(buf, query.captures[capture_id], node)
  end
  return captures, buf
end

return capture_builder
