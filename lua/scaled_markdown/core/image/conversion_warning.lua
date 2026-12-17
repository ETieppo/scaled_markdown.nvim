local plugin_notifier =
  require 'scaled_markdown.core.notification.plugin_notifier'
local process_output = require 'scaled_markdown.core.process.process_output'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'

local MESSAGE_FORMAT = '%s %s: %s'
local TIMED_OUT_FORMAT = '%s timed out'
local EXIT_CODE_FORMAT = '%s exited with code %d'
local MAGICK_ERROR_LOCATION_PATTERN = '%s+@%s+%S+$'

---@class conversion_warning
local conversion_warning = { KEEPS_LABEL_OUTCOME = 'keeps its label' }

---@type table<string, boolean>
local reported_paths = {}

---@param command string[]
---@param result vim.SystemCompleted
---@return string
function conversion_warning.describe(command, result)
  local last_line = process_output.last_line(result.stderr or '')
  if last_line then
    return (last_line:gsub(MAGICK_ERROR_LOCATION_PATTERN, ''))
  end
  local program = vim.fs.basename(command[1] or '')
  if result.code == process_runner.TIMEOUT_EXIT_CODE then
    return TIMED_OUT_FORMAT:format(program)
  end
  return EXIT_CODE_FORMAT:format(program, result.code)
end

---@param path string
---@param outcome string
---@param reason string
function conversion_warning.report(path, outcome, reason)
  if reported_paths[path] then return end
  reported_paths[path] = true
  plugin_notifier.notify(
    MESSAGE_FORMAT:format(vim.fs.basename(path), outcome, reason),
    vim.log.levels.WARN
  )
end

function conversion_warning.reset() reported_paths = {} end

return conversion_warning
