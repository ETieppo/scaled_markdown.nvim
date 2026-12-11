local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'

---@class executable_health
local executable_health = {}

---@param command string
---@param found_format string
---@return boolean
local function report_found(command, found_format)
  if not executable_lookup.exists(command) then return false end
  vim.health.ok(found_format:format(command))
  return true
end

---@param command string
---@param found_format string
---@param missing_format string
---@param advice string|string[]
function executable_health.report(command, found_format, missing_format, advice)
  if not report_found(command, found_format) then
    vim.health.warn(missing_format:format(command), advice)
  end
end

---@param command string
---@param found_format string
---@param missing_format string
function executable_health.report_optional(
  command,
  found_format,
  missing_format
)
  if not report_found(command, found_format) then
    vim.health.info(missing_format:format(command))
  end
end

return executable_health
