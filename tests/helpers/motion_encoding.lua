local animated_image_frames =
  require 'scaled_markdown.core.image.animated_image_frames'
local video_frames = require 'scaled_markdown.core.image.video_frames'

local WAIT_MS = 10000

---@class MotionEncodeOutcomeProps
---@field chunk? FrameChunkProps
---@field frames? string[]
---@field failure? string
---@field is_done boolean

---@class motion_encoding
local motion_encoding = { WIDTH = 24, HEIGHT = 12 }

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

---@param colors string[]
---@return string path
function motion_encoding.write_gif(colors)
  local path = vim.fn.tempname() .. '.gif'
  local command = {
    'magick',
    '-delay',
    '20',
    '-size',
    ('%dx%d'):format(motion_encoding.WIDTH, motion_encoding.HEIGHT),
  }
  for _, color in ipairs(colors) do
    command[#command + 1] = 'xc:' .. color
  end
  command[#command + 1] = path
  vim.system(command):wait()
  return path
end

---@param path string
---@return MotionEncodeOutcomeProps
function motion_encoding.encode_gif(path)
  ---@type MotionEncodeOutcomeProps
  local outcome = { is_done = false }
  animated_image_frames.encode(
    motion_encoding.props(path, 'gif', false),
    function(chunk, failure)
      outcome.chunk, outcome.failure, outcome.is_done = chunk, failure, true
    end
  )
  vim.wait(WAIT_MS, function() return outcome.is_done end)
  return outcome
end

---@param path string
---@param span VideoSpanProps
---@param is_wanted? fun(): boolean
---@return MotionEncodeOutcomeProps
function motion_encoding.convert_video(path, span, is_wanted)
  ---@type MotionEncodeOutcomeProps
  local outcome = { is_done = false }
  video_frames.convert {
    encode = motion_encoding.props(path, 'mov', true),
    span = span,
    is_wanted = is_wanted or function() return true end,
    on_done = function(frames, failure)
      outcome.frames, outcome.failure, outcome.is_done = frames, failure, true
    end,
  }
  vim.wait(WAIT_MS, function() return outcome.is_done end)
  return outcome
end

return motion_encoding
