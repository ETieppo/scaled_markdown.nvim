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
---@field video_frame_rate number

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
  local encoder = props.is_video and video_frames or animated_image_frames
  encoder.encode(props, directory, function(motion, failure)
    local is_wanted = on_update(motion, failure)
    if not motion or motion.is_complete or is_wanted == false then
      vim.fn.delete(directory, 'rf')
    end
    return is_wanted
  end)
end

return motion_frames
