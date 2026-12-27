local ffmpeg_input = require 'scaled_markdown.core.image.ffmpeg_input'
local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'

local PIXEL_FORMAT = 'rgb24'

---@class png_frames
local png_frames = {
  SCALE_SUFFIX = frame_encoding.RGB_SCALE_SUFFIX,
  FILES = numbered_files.define('frame', 'png'),
  END_MARKER = '\0\0\0\0IEND\174B`\130',
}

---@return string[]
function png_frames.output_arguments()
  return {
    '-f',
    'image2pipe',
    '-c:v',
    'png',
    '-pix_fmt',
    PIXEL_FORMAT,
    ffmpeg_input.STANDARD_OUTPUT,
  }
end

---@param png string
---@param props MotionEncodeProps
---@return string
function png_frames.build(png, props)
  return kitty_frame.build(
    props.image_id --[[@as integer]],
    png,
    props.width,
    props.height
  )
end

return png_frames
