local CELL_DIACRITICS = require 'scaled_markdown.core.text_art.cell_diacritics'

local PLACEHOLDER_CODEPOINT = 0x10EEEE

---@class graphics_placeholder_builder
local graphics_placeholder_builder = {}

---@return integer
function graphics_placeholder_builder.max_rows() return #CELL_DIACRITICS end

---@param columns integer
---@param rows integer
---@return string[]
function graphics_placeholder_builder.build_lines(columns, rows)
  local placeholder = vim.fn.nr2char(PLACEHOLDER_CODEPOINT)
  ---@type string[]
  local lines = {}
  for row_index = 1, math.min(rows, #CELL_DIACRITICS) do
    ---@type string[]
    local cells = {}
    for column = 1, columns do
      local column_diacritic = CELL_DIACRITICS[column]
      cells[column] = column_diacritic
          and placeholder .. CELL_DIACRITICS[row_index] .. column_diacritic
        or placeholder
    end
    lines[row_index] = table.concat(cells)
  end
  return lines
end

---@param character string
---@return boolean
function graphics_placeholder_builder.is_placeholder(character)
  return vim.fn.char2nr(character) == PLACEHOLDER_CODEPOINT
end

return graphics_placeholder_builder
