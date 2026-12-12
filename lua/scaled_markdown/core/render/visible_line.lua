local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'

---@class VisibleLineProps
---@field text string
---@field start_col integer
---@field end_col integer

---@class visible_line
local visible_line = {}

---@param entry ExtmarkBatchEntryProps
---@return string
local function join_text(entry)
  ---@type string[]
  local parts = {}
  for _, chunk in ipairs(entry.options.virt_text or {}) do
    parts[#parts + 1] = chunk[1]
  end
  return table.concat(parts)
end

---@param line string
---@param row integer
---@param entries ExtmarkBatchEntryProps[]
---@return table<integer, string>? replacement_by_col
---@return table<integer, string> inserted_by_col
local function collect_changes(line, row, entries)
  ---@type table<integer, string>
  local replacement_by_col, inserted_by_col = {}, {}
  for _, entry in ipairs(entries) do
    local options = entry.options
    local end_row = options.end_row or entry.row
    if options.conceal and entry.row <= row and row <= end_row then
      local first_col = entry.row == row and entry.col or 0
      local end_col = end_row == row and options.end_col or #line
      for col = first_col, end_col - 1 do
        replacement_by_col[col] = col == first_col
            and concealed_range.replacement_text(options.conceal)
          or ''
      end
    end
    if entry.row == row then
      if options.conceal_lines then return nil, {} end
      local position = options.virt_text_pos
      if position == VIRTUAL_TEXT_POSITION_ENUM.INLINE then
        inserted_by_col[entry.col] = (inserted_by_col[entry.col] or '')
          .. join_text(entry)
      elseif options.virt_text then
        return nil, {}
      end
    end
  end
  return replacement_by_col, inserted_by_col
end

---@param line string
---@param row integer
---@param entries ExtmarkBatchEntryProps[]
---@return VisibleLineProps?
function visible_line.read(line, row, entries)
  local replacement_by_col, inserted_by_col =
    collect_changes(line, row, entries)
  if not replacement_by_col then return nil end
  ---@type string[]
  local parts = {}
  ---@type integer?, integer?
  local start_col, end_col = nil, nil
  local inserted_start, inserted_end = nil, nil
  for col = 0, #line do
    local inserted = inserted_by_col[col]
    if inserted then
      parts[#parts + 1] = inserted
      inserted_start, inserted_end = inserted_start or col, col
    end
    local character = line:sub(col + 1, col + 1)
    parts[#parts + 1] = replacement_by_col[col] or character
    if not replacement_by_col[col] and character:match '%S' then
      start_col, end_col = start_col or col, col + 1
    end
  end
  start_col, end_col = start_col or inserted_start, end_col or inserted_end
  if not start_col or not end_col then return nil end
  return {
    text = (table.concat(parts):gsub('%s+$', '')),
    start_col = start_col,
    end_col = end_col,
  }
end

return visible_line
