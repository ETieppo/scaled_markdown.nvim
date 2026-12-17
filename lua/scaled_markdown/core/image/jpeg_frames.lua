local iterm_image = require 'scaled_markdown.core.terminal.iterm_image'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'

local SCALE_SUFFIX = ':out_color_matrix=bt601:out_range=full'
local PIXEL_FORMAT = 'yuvj420p'
local QUALITY = '4'

---@class jpeg_frames
local jpeg_frames = {
  SCALE_SUFFIX = SCALE_SUFFIX,
  FILES = numbered_files.define('frame', 'jpg'),
}

---@param directory string
---@return string[]
function jpeg_frames.output_arguments(directory)
  return {
    '-f',
    'image2',
    '-c:v',
    'mjpeg',
    '-pix_fmt',
    PIXEL_FORMAT,
    '-q:v',
    QUALITY,
    numbered_files.template_path(jpeg_frames.FILES, directory),
  }
end

---@param jpeg string
---@param props MotionEncodeProps
---@return string
function jpeg_frames.build(jpeg, props)
  return iterm_image.build(jpeg, props.width, props.height)
end

return jpeg_frames
