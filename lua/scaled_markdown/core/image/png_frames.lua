local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'

local PIXEL_FORMAT = 'rgb24'

---@class png_frames
local png_frames = {
  SCALE_SUFFIX = frame_encoding.RGB_SCALE_SUFFIX,
  FILES = numbered_files.define('frame', 'png'),
}

---@param directory string
---@return string[]
function png_frames.output_arguments(directory)
  return {
    '-f',
    'image2',
    '-c:v',
    'png',
    '-pix_fmt',
    PIXEL_FORMAT,
    numbered_files.template_path(png_frames.FILES, directory),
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
