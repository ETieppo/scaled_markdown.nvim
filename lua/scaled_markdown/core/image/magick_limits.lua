---@type string[]
local LIMIT_ARGUMENTS = {
  '-limit',
  'disk',
  '1GiB',
  '-limit',
  'width',
  '16KP',
  '-limit',
  'height',
  '16KP',
  '-limit',
  'area',
  '128MP',
  '-limit',
  'time',
  '60',
}

---@class magick_limits
local magick_limits = { TIMEOUT_MS = 60000 }

---@param executable string
---@param subcommand? string
---@return string[]
function magick_limits.limited_command(executable, subcommand)
  ---@type string[]
  local command = { executable }
  if subcommand then command[#command + 1] = subcommand end
  return vim.list_extend(command, LIMIT_ARGUMENTS)
end

return magick_limits
