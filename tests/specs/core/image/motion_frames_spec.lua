local expect = require 'harness.assertions'
local motion_frames = require 'scaled_markdown.core.image.motion_frames'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local WAIT_MS = 10000
local WIDTH = 24
local HEIGHT = 12
local VIDEO_FRAMES = 12
local VIDEO_FRAME_MS = 83
local LONG_VIDEO_SECONDS = 50
local LONG_VIDEO_FRAME_MS = 166
local HUGE_CANVAS = '5000x5000+0+0'

---@class MotionEncodeOutcomeProps
---@field updates MotionFramesProps[]
---@field failure? string

---@param props MotionEncodeProps
---@return MotionFramesProps?
---@return MotionEncodeOutcomeProps
local function encode(props)
  ---@type MotionEncodeOutcomeProps
  local outcome = { updates = {} }
  local is_done = false
  motion_frames.encode(props, function(update, failure)
    if not update then
      outcome.failure = failure
      is_done = true
      return false
    end
    outcome.updates[#outcome.updates + 1] = update
    is_done = update.is_complete
    return true
  end)
  vim.wait(WAIT_MS, function() return is_done end)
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
---@param seconds integer
---@return vim.SystemCompleted
local function make_video(path, seconds)
  return vim
    .system({
      'ffmpeg',
      '-v',
      'error',
      '-f',
      'lavfi',
      '-i',
      'testsrc=size=64x48:rate=12',
      '-t',
      tostring(seconds),
      '-pix_fmt',
      'yuv420p',
      path,
    })
    :wait()
end

---@param path string
---@param reader string
---@param is_video boolean
---@return MotionEncodeProps
local function encode_props(path, reader, is_video)
  return {
    path = path,
    reader = reader,
    is_video = is_video,
    width = WIDTH,
    height = HEIGHT,
    background = '#000000',
    magick = 'magick',
    ffmpeg = 'ffmpeg',
  }
end

spec.describe('motion_frames', function()
  spec.it('encodes each frame of an animated GIF with its delay', function()
    spec.skip_unless(vim.fn.executable 'magick' == 1, 'magick is not installed')
    local path = vim.fn.tempname() .. '.gif'
    vim
      .system({
        'magick',
        '-delay',
        '20',
        '-size',
        ('%dx%d'):format(WIDTH, HEIGHT),
        'xc:red',
        'xc:blue',
        'xc:green',
        path,
      })
      :wait()
    local motion = encode(encode_props(path, 'gif', false))
    vim.fn.delete(path)
    expect.truthy(motion, 'encoded')
    expect.equal(motion and #motion.frames, 3, 'frames')
    expect.deep_equal(motion and motion.delays_ms, { 200, 200, 200 }, 'delays')
    expect.matches(
      motion and motion.frames[1] or '',
      ('"1;1;%d;%d'):format(WIDTH, HEIGHT),
      'frame size'
    )
  end)

  spec.it('delivers the frames of a video in order, batch by batch', function()
    spec.skip_unless(
      vim.fn.executable 'magick' == 1 and vim.fn.executable 'ffmpeg' == 1,
      'magick or ffmpeg is not installed'
    )
    stub.replace(vim.uv, 'available_parallelism', function() return 1 end)
    local path = vim.fn.tempname() .. '.mp4'
    expect.equal(make_video(path, 1).code, 0, 'test video made')
    local motion, outcome = encode(encode_props(path, 'mov', true))
    vim.fn.delete(path)
    expect.truthy(motion, 'encoded')
    expect.equal(#outcome.updates, 2, 'one update per batch')
    expect.falsy(outcome.updates[1].is_complete, 'first batch before the rest')
    expect.equal(motion and #motion.frames, VIDEO_FRAMES, 'frames')
    expect.equal(motion and motion.delays_ms[1], VIDEO_FRAME_MS, 'delay')
    expect.matches(
      motion and motion.frames[VIDEO_FRAMES] or '',
      ('"1;1;%d;%d'):format(WIDTH, HEIGHT),
      'frame size'
    )
  end)

  spec.it('lowers the frame rate of a long video to show more of it', function()
    spec.skip_unless(
      vim.fn.executable 'magick' == 1 and vim.fn.executable 'ffmpeg' == 1,
      'magick or ffmpeg is not installed'
    )
    local path = vim.fn.tempname() .. '.mp4'
    expect.equal(make_video(path, LONG_VIDEO_SECONDS).code, 0, 'video made')
    local motion = encode(encode_props(path, 'mov', true))
    vim.fn.delete(path)
    expect.equal(motion and motion.delays_ms[1], LONG_VIDEO_FRAME_MS, 'delay')
    expect.at_least(motion and #motion.frames or 0, 299, 'whole video')
  end)

  spec.it('keeps an animation still when it is too large to read', function()
    spec.skip_unless(vim.fn.executable 'magick' == 1, 'magick is not installed')
    local path = vim.fn.tempname() .. '.gif'
    local made = vim
      .system({
        'magick',
        '-delay',
        '20',
        '-size',
        '10x10',
        'xc:red',
        'xc:blue',
        '-set',
        'page',
        HUGE_CANVAS,
        path,
      })
      :wait()
    expect.equal(made.code, 0, 'test animation made')
    local started = vim.uv.hrtime()
    local motion = encode(encode_props(path, 'gif', false))
    local elapsed_ms = (vim.uv.hrtime() - started) / 1e6
    vim.fn.delete(path)
    expect.is_nil(motion, 'stays still')
    expect.truthy(elapsed_ms < WAIT_MS, 'answered')
  end)

  spec.it('names the reason when a video cannot be read', function()
    spec.skip_unless(
      vim.fn.executable 'magick' == 1 and vim.fn.executable 'ffmpeg' == 1,
      'magick or ffmpeg is not installed'
    )
    local path = vim.fn.tempname() .. '.mp4'
    vim.fn.writefile({ 'not a video' }, path)
    local motion, outcome = encode(encode_props(path, 'mov', true))
    vim.fn.delete(path)
    expect.is_nil(motion, 'stays still')
    expect.truthy(
      outcome.failure and outcome.failure ~= '',
      'a reason for the warning'
    )
  end)
end)
