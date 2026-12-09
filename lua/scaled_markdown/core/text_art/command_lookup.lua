---@class command_lookup
local command_lookup = {}

---@type table<string, boolean>
local is_executable_by_command = {}

---@param command string
---@return boolean
function command_lookup.is_executable(command)
  if is_executable_by_command[command] == nil then
    is_executable_by_command[command] = vim.fn.executable(command) == 1
  end
  return is_executable_by_command[command]
end

function command_lookup.clear() is_executable_by_command = {} end

return command_lookup
