local LINE_PATTERN = '[^\r\n]+'

---@class process_output
local process_output = {}

---@param output string
---@param is_skipped? fun(line: string): boolean
---@return string?
function process_output.last_line(output, is_skipped)
  ---@type string?
  local found = nil
  for line in output:gmatch(LINE_PATTERN) do
    local trimmed = vim.trim(line)
    if trimmed ~= '' and not (is_skipped and is_skipped(line)) then
      found = trimmed
    end
  end
  return found
end

return process_output
