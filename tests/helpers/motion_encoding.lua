local motion_frames = require 'scaled_markdown.core.image.motion_frames'

local WAIT_MS = 10000

---@class MotionEncodeOutcomeProps
---@field updates MotionFramesProps[]
---@field failure? string
---@field is_done boolean

---@class motion_encoding
local motion_encoding = { WIDTH = 24, HEIGHT = 12 }

---@param props MotionEncodeProps
---@return MotionFramesProps?
---@return MotionEncodeOutcomeProps
function motion_encoding.encode(props)
  ---@type MotionEncodeOutcomeProps
  local outcome = { updates = {}, is_done = false }
  motion_frames.encode(props, function(update, failure)
    if not update then
      outcome.failure = failure
      outcome.is_done = true
      return false
    end
    outcome.updates[#outcome.updates + 1] = update
    outcome.is_done = update.is_complete
    return true
  end)
  vim.wait(WAIT_MS, function() return outcome.is_done end)
  if #outcome.updates == 0 or outcome.failure then return nil, outcome end
  ---@type MotionFramesProps
  local motion = { frames = {}, delays_ms = {}, is_complete = false }
  for _, update in ipairs(outcome.updates) do
    vim.list_extend(motion.frames, update.frames)
    vim.list_extend(motion.delays_ms, update.delays_ms)
    motion.is_complete = update.is_complete
  end
  return motion, outcome
end

---@param path string
---@param reader string
---@param is_video boolean
---@return MotionEncodeProps
function motion_encoding.props(path, reader, is_video)
  return {
    path = path,
    reader = reader,
    is_video = is_video,
    width = motion_encoding.WIDTH,
    height = motion_encoding.HEIGHT,
    background = '#000000',
    magick = 'magick',
    ffmpeg = 'ffmpeg',
    video_frame_rate = 12,
  }
end

return motion_encoding
