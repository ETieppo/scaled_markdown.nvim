local buffer_line = require 'scaled_markdown.core.buffer.buffer_line'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local ALL_NAMESPACES = -1
local HIGHLIGHTS_QUERY = 'highlights'
local SHOWN_LEVEL = 0
local BLANK_REPLACEMENT_LEVEL = 1
local HIDDEN_LEVEL = 3

---@class ConcealedRangeProps
---@field start_col integer
---@field end_col integer
---@field replacement string

---@class ConcealedRowProps
---@field characters string[]
---@field is_hidden table<integer, boolean>
---@field shown_width_by_col table<integer, integer>

---@alias ConcealedColumnCounterFn fun(row: integer, col: integer, is_counted?: fun(col: integer): boolean): integer

---@class concealed_columns
local concealed_columns = {}

---@param ranges ConcealedRangeProps[]
---@param buf integer
---@param row integer
---@param line_length integer
local function add_extmarks(ranges, buf, row, line_length)
  local extmarks = vim.api.nvim_buf_get_extmarks(
    buf,
    ALL_NAMESPACES,
    { row, 0 },
    { row, -1 },
    { details = true, overlap = true }
  )
  for _, extmark in ipairs(extmarks) do
    local details = extmark[4] --[[@as vim.api.keyset.extmark_details]]
    if details.conceal and details.end_row then
      ranges[#ranges + 1] = {
        start_col = extmark[2] < row and 0 or extmark[3],
        end_col = details.end_row == row and details.end_col or line_length,
        replacement = concealed_range.replacement_text(details.conceal),
      }
    end
  end
end

---@param ranges ConcealedRangeProps[]
---@param buf integer
---@param row integer
---@param line_length integer
local function add_highlights(ranges, buf, row, line_length)
  local highlighter = vim.treesitter.highlighter.active[buf]
  if not highlighter then return end
  highlighter.tree:for_each_tree(function(tree, language_tree)
    local query =
      vim.treesitter.query.get(language_tree:lang(), HIGHLIGHTS_QUERY)
    local first_row, _, last_row = tree:root():range()
    if not query or row < first_row or row > last_row then return end
    for id, node, metadata in
      query:iter_captures(tree:root(), buf, row, row + 1)
    do
      local replacement = metadata.conceal
        or (metadata[id] and metadata[id].conceal)
      local range = vim.treesitter.get_range(node, buf, metadata[id])
      local start_row, start_col = range[1], range[2]
      local end_row, end_col = range[4], range[5]
      if replacement and start_row <= row and end_row >= row then
        ranges[#ranges + 1] = {
          start_col = start_row < row and 0 or start_col,
          end_col = end_row > row and line_length or end_col,
          replacement = concealed_range.replacement_text(replacement),
        }
      end
    end
  end)
end

---@param level integer
---@param replacement string
---@return integer
local function replacement_width(level, replacement)
  if level == HIDDEN_LEVEL then return 0 end
  if replacement ~= '' then return utf8_text.display_width(replacement) end
  return level == BLANK_REPLACEMENT_LEVEL and 1 or 0
end

---@param win integer
---@param level integer
---@param row integer
---@return ConcealedRowProps
local function read_row(win, level, row)
  local buf = vim.api.nvim_win_get_buf(win)
  local line = buffer_line.read(buf, row)
  ---@type ConcealedRangeProps[]
  local ranges = {}
  add_extmarks(ranges, buf, row, #line)
  add_highlights(ranges, buf, row, #line)
  ---@type ConcealedRowProps
  local row_dto = {
    characters = utf8_text.split_characters(line),
    is_hidden = {},
    shown_width_by_col = {},
  }
  for _, range in ipairs(ranges) do
    if not row_dto.is_hidden[range.start_col] then
      row_dto.shown_width_by_col[range.start_col] =
        replacement_width(level, range.replacement)
    end
    for hidden_col = range.start_col, range.end_col - 1 do
      row_dto.is_hidden[hidden_col] = true
    end
  end
  return row_dto
end

---@param win integer
---@return boolean
function concealed_columns.is_concealing(win)
  return vim.wo[win].conceallevel ~= SHOWN_LEVEL
end

---@param win integer
---@return ConcealedColumnCounterFn
function concealed_columns.counter(win)
  local level = vim.wo[win].conceallevel
  ---@type table<integer, ConcealedRowProps>
  local row_dto_by_row = {}
  return function(row, col, is_counted)
    if level == SHOWN_LEVEL then return 0 end
    local row_dto = row_dto_by_row[row] or read_row(win, level, row)
    row_dto_by_row[row] = row_dto
    local columns = 0
    local character_col = 0
    for _, character in ipairs(row_dto.characters) do
      if character_col >= col then break end
      if
        row_dto.is_hidden[character_col]
        and (not is_counted or is_counted(character_col))
      then
        columns = columns
          + utf8_text.display_width(character)
          - (row_dto.shown_width_by_col[character_col] or 0)
      end
      character_col = character_col + #character
    end
    return columns
  end
end

---@param win integer
---@param row integer
---@param col integer
---@param is_counted? fun(col: integer): boolean
---@return integer
function concealed_columns.count_before(win, row, col, is_counted)
  return concealed_columns.counter(win)(row, col, is_counted)
end

return concealed_columns
