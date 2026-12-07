---@class ffmpeg_input
local ffmpeg_input = {}

---@param demuxer string
---@param path string
---@return string[]
function ffmpeg_input.arguments(demuxer, path)
  return { '-protocol_whitelist', 'file', '-f', demuxer, '-i', path }
end

return ffmpeg_input
