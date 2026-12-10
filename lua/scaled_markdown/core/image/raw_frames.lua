local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local numbered_files = require 'scaled_markdown.core.file.numbered_files'

local SCALE_SUFFIX = ',format=rgb24'
local PIXEL_FORMAT = 'rgb565'
local BYTES_PER_PIXEL = 2
local SOURCE_FILE = 'frames.raw'
local SCRIPT_FILE = 'frame_encoder_script.lua'
local MODULE_ROOT_MODIFIER = ':h:h:h'
local MODULE_PATTERN = '/?.lua;'
local SET_MODULE_PATH_FORMAT = 'lua package.path = %q .. package.path'

local script_directory =
  vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, 'S').source:sub(2)))
local module_root = vim.fn.fnamemodify(script_directory, MODULE_ROOT_MODIFIER)

---@class raw_frames
local raw_frames = { SCALE_SUFFIX = SCALE_SUFFIX }

---@param width integer
---@param height integer
---@return integer
function raw_frames.frame_bytes(width, height)
  return width * height * BYTES_PER_PIXEL
end

---@param directory string
---@return string
function raw_frames.source_path(directory)
  return vim.fs.joinpath(directory, SOURCE_FILE)
end

---@param directory string
---@return string[]
function raw_frames.output_arguments(directory)
  return {
    '-f',
    'rawvideo',
    '-pix_fmt',
    PIXEL_FORMAT,
    raw_frames.source_path(directory),
  }
end

---@param directory string
---@param index integer
---@return string
function raw_frames.encoded_path(directory, index)
  return numbered_files.path(frame_encoding.SIXEL_FRAME_FILES, directory, index)
end

---@param directory string
---@param width integer
---@param height integer
---@return integer
function raw_frames.count(directory, width, height)
  local stat = vim.uv.fs_stat(raw_frames.source_path(directory))
  if not stat then return 0 end
  return math.floor(stat.size / raw_frames.frame_bytes(width, height))
end

---@param directory string
---@param width integer
---@param height integer
---@param first integer
---@param last integer
---@return string[]
function raw_frames.build_encode_command(
  directory,
  width,
  height,
  first,
  last
)
  return {
    vim.v.progpath,
    '--clean',
    '--headless',
    '--cmd',
    SET_MODULE_PATH_FORMAT:format(module_root .. MODULE_PATTERN),
    '-l',
    vim.fs.joinpath(script_directory, SCRIPT_FILE),
    directory,
    tostring(width),
    tostring(height),
    tostring(first),
    tostring(last),
  }
end

return raw_frames
