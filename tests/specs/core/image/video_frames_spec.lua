local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local motion_encoding = require 'helpers.motion_encoding'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type string[]
local TOOLS = { 'magick', 'ffmpeg' }
local VIDEO_FRAMES = 12
local VIDEO_FRAME_MS = 83
local LONG_VIDEO_SECONDS = 50
local LONG_VIDEO_FRAME_MS = 166

local function skip_without_tools()
  spec.skip_unless(
    environment.has_executables(TOOLS),
    environment.missing_reason(TOOLS)
  )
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

spec.describe('video_frames', function()
  spec.it('delivers the frames of a video in order, batch by batch', function()
    skip_without_tools()
    stub.replace(vim.uv, 'available_parallelism', function() return 1 end)
    local path = vim.fn.tempname() .. '.mp4'
    expect.equal(make_video(path, 1).code, 0, 'test video made')
    local motion, outcome =
      motion_encoding.encode(motion_encoding.props(path, 'mov', true))
    vim.fn.delete(path)
    expect.truthy(motion, 'encoded')
    expect.equal(#outcome.updates, 2, 'one update per batch')
    expect.falsy(outcome.updates[1].is_complete, 'first batch before the rest')
    expect.equal(motion and #motion.frames, VIDEO_FRAMES, 'frames')
    expect.equal(motion and motion.delays_ms[1], VIDEO_FRAME_MS, 'delay')
    expect.matches(
      motion and motion.frames[VIDEO_FRAMES] or '',
      ('"1;1;%d;%d'):format(motion_encoding.WIDTH, motion_encoding.HEIGHT),
      'frame size'
    )
  end)

  spec.it('lowers the frame rate of a long video to show more of it', function()
    skip_without_tools()
    local path = vim.fn.tempname() .. '.mp4'
    expect.equal(make_video(path, LONG_VIDEO_SECONDS).code, 0, 'video made')
    local motion =
      motion_encoding.encode(motion_encoding.props(path, 'mov', true))
    vim.fn.delete(path)
    expect.equal(motion and motion.delays_ms[1], LONG_VIDEO_FRAME_MS, 'delay')
    expect.at_least(motion and #motion.frames or 0, 299, 'whole video')
  end)

  spec.it('names the reason when a video cannot be read', function()
    skip_without_tools()
    local path = vim.fn.tempname() .. '.mp4'
    vim.fn.writefile({ 'not a video' }, path)
    local motion, outcome =
      motion_encoding.encode(motion_encoding.props(path, 'mov', true))
    vim.fn.delete(path)
    expect.is_nil(motion, 'stays still')
    expect.truthy(
      outcome.failure and outcome.failure ~= '',
      'a reason for the warning'
    )
  end)
end)
