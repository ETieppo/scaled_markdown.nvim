local ESCAPE_CHARACTER = '\\'
local COMMENT_CHARACTER = '%'
local ROW_SEPARATOR = '\n'
local LINE_SEPARATOR = ' '
local LABEL_PATTERN = '\\label%s*%b{}%s*'

---@class latex_formula_line
local latex_formula_line = {}

---@param row_text string
---@return string
local function strip_comment(row_text)
  local index = 1
  while index <= #row_text do
    local character = row_text:sub(index, index)
    if character == ESCAPE_CHARACTER then
      index = index + 2
    elseif character == COMMENT_CHARACTER then
      return row_text:sub(1, index - 1)
    else
      index = index + 1
    end
  end
  return row_text
end

---@param source string
---@return string
function latex_formula_line.build(source)
  ---@type string[]
  local parts = {}
  for _, row_text in ipairs(vim.split(source, ROW_SEPARATOR, { plain = true })) do
    local part = vim.trim(strip_comment(row_text))
    if part ~= '' then parts[#parts + 1] = part end
  end
  local formula = table.concat(parts, LINE_SEPARATOR):gsub(LABEL_PATTERN, '')
  return vim.trim(formula)
end

return latex_formula_line
