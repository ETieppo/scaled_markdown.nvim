local numbered_files = require 'scaled_markdown.core.file.numbered_files'
local playback_icon = require 'scaled_markdown.core.image.playback_icon'

---@class MotionEncodeProps
---@field path string
---@field reader string
---@field is_video boolean
---@field is_jpeg? boolean
---@field width integer
---@field height integer
---@field background string
---@field magick string
---@field ffmpeg string
---@field video_frame_rate number

---@class frame_encoding
local frame_encoding = {
  SIXEL_COLORS = tostring(playback_icon.FRAME_COLORS),
  MAX_TOTAL_BYTES = 64 * 1024 * 1024,
  SIXEL_FRAME_FILES = numbered_files.define('frame', 'six'),
}

---@param props MotionEncodeProps
---@return string[]
function frame_encoding.frame_options(props)
  return {
    '-alpha',
    'remove',
    '-alpha',
    'off',
    '-resize',
    ('%dx%d!'):format(props.width, props.height),
    '-colors',
    frame_encoding.SIXEL_COLORS,
  }
end

return frame_encoding
