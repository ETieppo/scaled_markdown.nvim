local LOG_LEVEL_OPTION = '-v'
local ERRORS_ONLY_LEVEL = 'error'

---@class ffmpeg_input
local ffmpeg_input = { STANDARD_OUTPUT = 'pipe:1' }

---@param executable string
---@return string[]
function ffmpeg_input.quiet_command(executable)
  return { executable, LOG_LEVEL_OPTION, ERRORS_ONLY_LEVEL }
end

---@param demuxer string
---@param path string
---@return string[]
function ffmpeg_input.arguments(demuxer, path)
  return { '-protocol_whitelist', 'file', '-f', demuxer, '-i', path }
end

return ffmpeg_input
