---@class magick_limits
local magick_limits = {
  ---@type string[]
  ARGUMENTS = {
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
  },
  TIMEOUT_MS = 60000,
}

return magick_limits
