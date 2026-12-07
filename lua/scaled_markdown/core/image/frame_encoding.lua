local playback_icon = require 'scaled_markdown.core.image.playback_icon'

---@class frame_encoding
local frame_encoding = {
  MAX_FRAMES = 300,
  SIXEL_COLORS = tostring(playback_icon.FRAME_COLORS),
  MAX_TOTAL_BYTES = 64 * 1024 * 1024,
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
