local SUCCESS_STATUS = 'OK'
local FAILURE_STATUS = 'ERR'
local RESULT_LINE_PATTERN = '^(%u+)%s+(%d+) (.*)$'
local MESSAGE_SEPARATOR = ' — '
local LINE_PATTERN = '[^\n]+'
local LINE_SEPARATOR = '\n'

---@class ratex_output
local ratex_output = {}

---@param rest string
---@param formula string?
---@return string
local function extract_message(rest, formula)
  if formula and rest:sub(1, #formula) == formula then
    local after_formula = rest:sub(#formula + 1)
    if after_formula:sub(1, #MESSAGE_SEPARATOR) == MESSAGE_SEPARATOR then
      return vim.trim(after_formula:sub(#MESSAGE_SEPARATOR + 1))
    end
  end
  local separator_start = rest:find(MESSAGE_SEPARATOR, 1, true)
  if not separator_start then return vim.trim(rest) end
  return vim.trim(rest:sub(separator_start + #MESSAGE_SEPARATOR))
end

---@param stdout string
---@param formulas string[]
---@return table<integer, string|true> result_by_index
function ratex_output.parse(stdout, formulas)
  ---@type table<integer, string|true>
  local result_by_index = {}
  for line in stdout:gmatch(LINE_PATTERN) do
    local status, number_text, rest = line:match(RESULT_LINE_PATTERN)
    local index = tonumber(number_text)
    if index and status == SUCCESS_STATUS then
      result_by_index[index] = true
    elseif index and status == FAILURE_STATUS then
      result_by_index[index] = extract_message(rest, formulas[index])
    end
  end
  return result_by_index
end

---@param output string
---@return string
function ratex_output.remainder(output)
  ---@type string[]
  local kept_lines = {}
  for line in output:gmatch(LINE_PATTERN) do
    if not line:match(RESULT_LINE_PATTERN) then
      kept_lines[#kept_lines + 1] = line
    end
  end
  return vim.trim(table.concat(kept_lines, LINE_SEPARATOR))
end

return ratex_output
