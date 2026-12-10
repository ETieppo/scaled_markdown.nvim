local file_reader = require 'scaled_markdown.core.file.file_reader'
local iterm_image = require 'scaled_markdown.core.terminal.iterm_image'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'

local SCALE_SUFFIX = ':out_color_matrix=bt601:out_range=full'
local PIXEL_FORMAT = 'yuvj420p'
local QUALITY = '4'
local FRAME_FILES = numbered_files.define('frame', 'jpg')

---@class jpeg_frames
local jpeg_frames = { SCALE_SUFFIX = SCALE_SUFFIX }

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
    numbered_files.template_path(FRAME_FILES, directory),
  }
end

---@param directory string
---@param width integer
---@param height integer
---@return string[]
function jpeg_frames.read(directory, width, height)
  ---@type string[]
  local frames = {}
  for _, path in ipairs(numbered_files.list(FRAME_FILES, directory)) do
    local content = file_reader.read(path) or ''
    frames[#frames + 1] = iterm_image.build(content, width, height)
  end
  return frames
end

return jpeg_frames
