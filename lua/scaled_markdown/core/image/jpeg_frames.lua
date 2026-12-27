local ffmpeg_input = require 'scaled_markdown.core.image.ffmpeg_input'
local iterm_image = require 'scaled_markdown.core.terminal.iterm_image'

local SCALE_SUFFIX = ':out_color_matrix=bt601:out_range=full'
local PIXEL_FORMAT = 'yuvj420p'
local QUALITY = '4'

---@class jpeg_frames
local jpeg_frames = {
  SCALE_SUFFIX = SCALE_SUFFIX,
  END_MARKER = '\255\217',
}

---@return string[]
function jpeg_frames.output_arguments()
  return {
    '-f',
    'image2pipe',
    '-c:v',
    'mjpeg',
    '-pix_fmt',
    PIXEL_FORMAT,
    '-q:v',
    QUALITY,
    ffmpeg_input.STANDARD_OUTPUT,
  }
end

---@param jpeg string
---@param props MotionEncodeProps
---@return string
function jpeg_frames.build(jpeg, props)
  return iterm_image.build(jpeg, props.width, props.height)
end

return jpeg_frames
