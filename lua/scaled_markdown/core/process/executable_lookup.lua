---@class executable_lookup
local executable_lookup = {}

---@type table<string, boolean>
local exists_by_command = {}

---@param command string
---@return boolean
function executable_lookup.exists(command)
  return vim.fn.executable(command) == 1
end

---@param command string
---@return boolean
function executable_lookup.exists_cached(command)
  if exists_by_command[command] == nil then
    exists_by_command[command] = executable_lookup.exists(command)
  end
  return exists_by_command[command]
end

function executable_lookup.clear_cache() exists_by_command = {} end

return executable_lookup
