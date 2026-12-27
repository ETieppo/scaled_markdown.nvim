local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local ffmpeg_stream = require 'scaled_markdown.core.image.ffmpeg_stream'
local motion_encoding = require 'helpers.motion_encoding'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local video_decoder = require 'scaled_markdown.core.image.video_decoder'
local video_frames = require 'scaled_markdown.core.image.video_frames'

---@type string[]
local TOOLS = { 'ffmpeg' }
local WAIT_MS = 10000
local FRAME_RATE = 12
local CHUNK_FRAMES = 12
local SECONDS = 4

---@return string
local function make_video()
  spec.skip_unless(
    environment.has_executables(TOOLS),
    environment.missing_reason(TOOLS)
  )
  local path = vim.fn.tempname() .. '.mp4'
  local source = 'testsrc=size=64x48:rate=' .. FRAME_RATE
  local command = { 'ffmpeg', '-v', 'error', '-f', 'lavfi', '-i', source }
  vim.list_extend(
    command,
    { '-t', tostring(SECONDS), '-pix_fmt', 'yuv420p', path }
  )
  expect.equal(vim.system(command):wait().code, 0, 'test video made')
  return path
end

---@param path string
---@param starts number[]
---@param decoder? VideoDecoderProps
---@param frame_rate? number
---@return string[][]
local function convert(path, starts, decoder, frame_rate)
  local encode = motion_encoding.props(path, 'mov', true)
  encode.is_jpeg = true
  ---@type string[][]
  local chunks = {}
  for index, start_seconds in ipairs(starts) do
    video_frames.convert {
      encode = encode,
      decoder = decoder,
      span = {
        start_seconds = start_seconds,
        frame_rate = frame_rate or FRAME_RATE,
        frame_count = CHUNK_FRAMES,
      },
      is_wanted = function() return true end,
      on_done = function(frames) chunks[index] = frames or {} end,
    }
  end
  vim.wait(WAIT_MS, function() return vim.tbl_count(chunks) == #starts end)
  return chunks
end

spec.describe('video_decoder', function()
  spec.it('reads chunks that follow each other in one go', function()
    local path = make_video()
    local starts = { 0, 1, 2, 3, 4 }
    local apart = convert(path, starts)
    local opened = stub.spy(ffmpeg_stream, 'open')
    local together = convert(path, starts, video_decoder.new())
    vim.fn.delete(path)
    expect.equal(#opened, 1, 'one ffmpeg')
    expect.equal(#together[4], CHUNK_FRAMES, 'last chunk')
    expect.equal(#together[5], 0, 'nothing past the end')
    expect.deep_equal(together, apart, 'same frames')
  end)

  spec.it('starts again for another place or frame rate', function()
    local path = make_video()
    local decoder = video_decoder.new()
    local opened = stub.spy(ffmpeg_stream, 'open')
    local first = convert(path, { 0, 1 }, decoder)
    local again = convert(path, { 0 }, decoder)
    expect.equal(#opened, 2, 'back to the start')
    expect.deep_equal(again[1], first[1], 'same frames')
    convert(path, { 1 }, decoder, FRAME_RATE / 2)
    expect.equal(#opened, 3, 'slower')
    vim.fn.delete(path)
  end)

  spec.it('answers a request that is no longer wanted', function()
    local opened = stub.spy(ffmpeg_stream, 'open')
    local is_done = false
    video_decoder.new().read {
      command = { 'ffmpeg' },
      end_marker = 'end',
      span = { start_seconds = 0, frame_rate = 1, frame_count = 1 },
      is_wanted = function() return false end,
      on_done = function() is_done = true end,
    }
    vim.wait(WAIT_MS, function() return is_done end)
    expect.truthy(is_done, 'answered')
    expect.equal(#opened, 0, 'nothing started')
  end)

  spec.it('names the reason when ffmpeg cannot start', function()
    ---@type string?
    local reason = nil
    video_decoder.new().read {
      command = { '/missing/ffmpeg' },
      end_marker = 'end',
      span = { start_seconds = 0, frame_rate = 1, frame_count = 1 },
      is_wanted = function() return true end,
      on_done = function(_, failure) reason = failure end,
    }
    vim.wait(WAIT_MS, function() return reason ~= nil end)
    expect.equal(reason, 'ffmpeg exited with code -1', 'reason')
  end)
end)
