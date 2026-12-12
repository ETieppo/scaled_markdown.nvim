local process_runner = require 'scaled_markdown.core.text_art.process_runner'

local TIMEOUT_FORMAT = '%s took longer than %d s and was stopped'
local EXIT_FORMAT = '%s exited with code %d'
local ANSI_ESCAPE_PATTERN = '\27%[[%d;]*%a'
local ERROR_LINE_PATTERN = '^%s*[%w_$]*Error:'
local LINE_SEPARATOR = '\n'
local TRAILING_SPACE_PATTERN = '%s+$'
local MILLISECONDS_PER_SECOND = 1000
---@type string[]
local STACK_LINE_PATTERNS = {
  '^%s+at ',
  '^%s*[%w_$.<>]+ %(%a[%w+.-]*://.*%)%s*$',
}

---@class mermaid_error
local mermaid_error = {}

---@param line string
---@return boolean
local function is_stack_line(line)
  for _, pattern in ipairs(STACK_LINE_PATTERNS) do
    if line:match(pattern) then return true end
  end
  return false
end

---@param stderr string
---@return string[]
local function split_lines(stderr)
  return vim.split(
    stderr:gsub(ANSI_ESCAPE_PATTERN, ''):gsub('\r', ''),
    LINE_SEPARATOR,
    { plain = true }
  )
end

---@param stderr? string
---@return string?
function mermaid_error.extract(stderr)
  ---@type string[]
  local message_lines = {}
  local is_inside = false
  for _, line in ipairs(split_lines(stderr or '')) do
    if not is_inside and line:match(ERROR_LINE_PATTERN) then
      is_inside = true
    elseif is_inside and is_stack_line(line) then
      break
    end
    if is_inside then
      message_lines[#message_lines + 1] = line:gsub(TRAILING_SPACE_PATTERN, '')
    end
  end
  local message = vim.trim(table.concat(message_lines, LINE_SEPARATOR))
  return message ~= '' and message or nil
end

---@param stderr string
---@return string?
local function last_line(stderr)
  local lines = vim.tbl_filter(
    ---@param line string
    ---@return boolean
    function(line) return vim.trim(line) ~= '' and not is_stack_line(line) end,
    split_lines(stderr)
  )
  return lines[#lines] and vim.trim(lines[#lines]) or nil
end

---@param command string
---@param result vim.SystemCompleted
---@param timeout_ms integer
---@return string
function mermaid_error.describe(command, result, timeout_ms)
  if result.code == process_runner.TIMEOUT_EXIT_CODE then
    return TIMEOUT_FORMAT:format(
      command,
      math.floor(timeout_ms / MILLISECONDS_PER_SECOND)
    )
  end
  local stderr = result.stderr or ''
  return mermaid_error.extract(stderr)
    or last_line(stderr)
    or EXIT_FORMAT:format(command, result.code)
end

return mermaid_error
