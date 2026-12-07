local animated_image_frames =
  require 'scaled_markdown.core.image.animated_image_frames'
local video_frames = require 'scaled_markdown.core.image.video_frames'

---@class MotionEncodeProps
---@field path string
---@field reader string
---@field is_video boolean
---@field width integer
---@field height integer
---@field background string
---@field magick string
---@field ffmpeg string

---@class MotionFramesProps
---@field frames string[]
---@field delays_ms integer[]
---@field is_complete boolean

---@alias MotionUpdateListener fun(motion: MotionFramesProps?, failure: string?): boolean?

---@class motion_frames
local motion_frames = {}

---@param props MotionEncodeProps
---@param on_update MotionUpdateListener
function motion_frames.encode(props, on_update)
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory, 'p')
  local function remove_directory() vim.fn.delete(directory, 'rf') end
  if props.is_video then
    video_frames.encode(props, directory, on_update, remove_directory)
    return
  end
  animated_image_frames.encode(props, directory, function(motion, failure)
    remove_directory()
    return on_update(motion, failure)
  end)
end

return motion_frames
