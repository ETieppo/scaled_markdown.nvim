local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local motion_encoding = require 'helpers.motion_encoding'
local raw_frames = require 'scaled_markdown.core.image.raw_frames'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type string[]
local TOOLS = { 'ffmpeg' }
local FRAME_RATE = 12
local CHUNK_FRAMES = 24
local CHUNK_SECONDS = CHUNK_FRAMES / FRAME_RATE
local STEADY_FILTER = 'null'
local PAUSED_FILTER = 'select=lt(t\\,1)+gt(t\\,4)'

local function skip_without_tools()
  spec.skip_unless(
    environment.has_executables(TOOLS),
    environment.missing_reason(TOOLS)
  )
end

---@param seconds integer
---@param filter string
---@return string
local function make_video(seconds, filter)
  local path = vim.fn.tempname() .. '.mp4'
  local made = vim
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
      '-vf',
      filter,
      '-fps_mode',
      'vfr',
      '-pix_fmt',
      'yuv420p',
      path,
    })
    :wait()
  expect.equal(made.code, 0, 'test video made')
  return path
end

---@param path string
---@param start_seconds number
---@param frame_count integer
---@return string[]
local function convert(path, start_seconds, frame_count)
  return motion_encoding.convert_video(path, {
    start_seconds = start_seconds,
    frame_rate = FRAME_RATE,
    frame_count = frame_count,
  }).frames or {}
end

---@param path string
---@param chunk_count integer
---@return string[]
local function convert_by_chunk(path, chunk_count)
  ---@type string[]
  local frames = {}
  for index = 0, chunk_count - 1 do
    vim.list_extend(frames, convert(path, index * CHUNK_SECONDS, CHUNK_FRAMES))
  end
  return frames
end

---@param seconds integer
---@param filter string
local function expect_chunks_join(seconds, filter)
  skip_without_tools()
  local path = make_video(seconds, filter)
  local whole = convert(path, 0, seconds * FRAME_RATE)
  local joined = convert_by_chunk(path, seconds / CHUNK_SECONDS)
  vim.fn.delete(path)
  expect.equal(#whole, seconds * FRAME_RATE, 'frames')
  expect.deep_equal(joined, whole, 'same frames')
end

spec.describe('video_frames', function()
  spec.it(
    'converts the frames asked for, in order',
    function() expect_chunks_join(6, STEADY_FILTER) end
  )

  spec.it(
    'keeps its place in a video that holds a frame',
    function() expect_chunks_join(6, PAUSED_FILTER) end
  )

  spec.it('draws each frame at the size of the picture', function()
    skip_without_tools()
    local path = make_video(1, STEADY_FILTER)
    local frames = convert(path, 0, 2)
    vim.fn.delete(path)
    expect.matches(
      frames[1] or '',
      ('"1;1;%d;%d'):format(motion_encoding.WIDTH, motion_encoding.HEIGHT),
      'frame size'
    )
  end)

  spec.it('converts fewer frames at the end of a video', function()
    skip_without_tools()
    local path = make_video(1, STEADY_FILTER)
    local last = convert(path, 0, CHUNK_FRAMES)
    local past = convert(path, CHUNK_SECONDS, CHUNK_FRAMES)
    vim.fn.delete(path)
    expect.equal(#last, FRAME_RATE, 'what is left')
    expect.equal(#past, 0, 'nothing past the end')
  end)

  spec.it('leaves no files behind', function()
    skip_without_tools()
    local path = make_video(1, STEADY_FILTER)
    local directory = vim.fn.tempname()
    stub.replace(vim.fn, 'tempname', function() return directory end)
    local is_wanted = true
    local span = { start_seconds = 0, frame_rate = FRAME_RATE, frame_count = 4 }
    motion_encoding.convert_video(path, span)
    expect.equal(vim.fn.isdirectory(directory), 0, 'converted')
    is_wanted = false
    local outcome = motion_encoding.convert_video(
      path,
      span,
      function() return is_wanted end
    )
    expect.truthy(outcome.is_done, 'answered')
    expect.equal(vim.fn.isdirectory(directory), 0, 'no longer wanted')
    vim.fn.delete(path)
  end)

  spec.it('names the reason when a frame cannot be converted', function()
    skip_without_tools()
    local path = make_video(1, STEADY_FILTER)
    stub.replace(raw_frames, 'count', function() return FRAME_RATE + 1 end)
    local outcome = motion_encoding.convert_video(
      path,
      { start_seconds = 0, frame_rate = FRAME_RATE, frame_count = FRAME_RATE }
    )
    vim.fn.delete(path)
    expect.is_nil(outcome.frames, 'no frames')
    expect.equal(outcome.failure, 'a video frame is incomplete', 'reason')
  end)

  spec.it('names the reason when a video cannot be read', function()
    skip_without_tools()
    local path = vim.fn.tempname() .. '.mp4'
    vim.fn.writefile({ 'not a video' }, path)
    local outcome = motion_encoding.convert_video(
      path,
      { start_seconds = 0, frame_rate = FRAME_RATE, frame_count = 4 }
    )
    vim.fn.delete(path)
    expect.is_nil(outcome.frames, 'stays still')
    expect.truthy(
      outcome.failure and outcome.failure ~= '',
      'a reason for the warning'
    )
  end)
end)
