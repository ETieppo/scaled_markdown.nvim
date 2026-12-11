local INDENT_PATTERN = '^[ \t>]*'
local LINE_SEPARATOR = '\n'

---@class fenced_block_dto_builder
local fenced_block_dto_builder = {}

---@param line string
---@param left_col integer
---@return integer
local function indent_width(line, left_col)
  return #line:sub(1, left_col):match(INDENT_PATTERN)
end

---@param code_block_dto CodeBlockProps
---@param line_at fun(row: integer): string
---@return string
local function read_text(code_block_dto, line_at)
  ---@type string[]
  local lines = {}
  for row = code_block_dto.first_content_row, code_block_dto.last_content_row do
    local line = line_at(row)
    lines[#lines + 1] =
      line:sub(indent_width(line, code_block_dto.left_col) + 1)
  end
  return table.concat(lines, LINE_SEPARATOR)
end

---@param code_block_dto CodeBlockProps
---@param line_at fun(row: integer): string
---@return FencedBlockProps?
function fenced_block_dto_builder.build(code_block_dto, line_at)
  local first_row = code_block_dto.opening_fence_row
  local last_row = code_block_dto.closing_fence_row
  if
    not first_row
    or not last_row
    or code_block_dto.last_content_row < code_block_dto.first_content_row
  then
    return nil
  end
  return {
    language = code_block_dto.language,
    first_row = first_row,
    last_row = last_row,
    first_content_row = code_block_dto.first_content_row,
    last_content_row = code_block_dto.last_content_row,
    prefix = line_at(last_row):sub(1, code_block_dto.left_col),
    content_col = function(row)
      return indent_width(line_at(row), code_block_dto.left_col)
    end,
    read_text = function() return read_text(code_block_dto, line_at) end,
  }
end

return fenced_block_dto_builder
