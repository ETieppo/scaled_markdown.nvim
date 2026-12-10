local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local motion_encoding = require 'helpers.motion_encoding'
local spec = require 'harness.spec'
local video_frames = require 'scaled_markdown.core.image.video_frames'

---@type string[]
local TOOLS = { 'ffmpeg' }
local WAIT_MS = 10000
local FRAME_RATE = 12
local CHUNK_FRAMES = 24
---@type integer[]
local COLOR = { 200, 50, 100 }
local COLOR_TOLERANCE = 8

local function skip_without_tools()
  spec.skip_unless(
    environment.has_executables(TOOLS),
    environment.missing_reason(TOOLS)
  )
end

---@param command string[]
---@return string
local function run(command)
  local result = vim.system(command):wait()
  expect.equal(result.code, 0, table.concat(command, ' '))
  return result.stdout or ''
end

---@param source string
---@param seconds integer
---@return string
local function make_video(source, seconds)
  local path = vim.fn.tempname() .. '.mp4'
  run {
    'ffmpeg',
    '-v',
    'error',
    '-f',
    'lavfi',
    '-i',
    source,
    '-t',
    tostring(seconds),
    '-vf',
    'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p',
    '-colorspace',
    'bt709',
    path,
  }
  return path
end

---@param path string
---@param start_seconds number
---@param frame_count integer
---@return string[]?
---@return string?
local function convert(path, start_seconds, frame_count)
  local encode = motion_encoding.props(path, 'mov', true)
  encode.is_jpeg = true
  local is_done = false
  ---@type string[]?
  local converted = nil
  ---@type string?
  local reason = nil
  video_frames.convert {
    encode = encode,
    span = {
      start_seconds = start_seconds,
      frame_rate = FRAME_RATE,
      frame_count = frame_count,
    },
    is_wanted = function() return true end,
    on_done = function(frames, failure)
      converted, reason, is_done = frames, failure, true
    end,
  }
  vim.wait(WAIT_MS, function() return is_done end)
  return converted, reason
end

spec.describe('jpeg_frames', function()
  spec.it('converts each frame to a jpeg of the picture size', function()
    skip_without_tools()
    local path = make_video('testsrc=size=64x48:rate=12', 1)
    local frames = convert(path, 0, 4) or {}
    vim.fn.delete(path)
    expect.equal(#frames, 4, 'frames')
    expect.matches(
      frames[1],
      ('width=%dpx;height=%dpx'):format(
        motion_encoding.WIDTH,
        motion_encoding.HEIGHT
      ),
      'size'
    )
    local content = vim.base64.decode(frames[1]:match ':([^:]*)\7$')
    expect.equal(content:sub(1, 2), '\255\216', 'jpeg')
  end)

  spec.it('joins chunks into the same frames', function()
    skip_without_tools()
    local path = make_video('testsrc=size=64x48:rate=12', 4)
    local whole = convert(path, 0, CHUNK_FRAMES * 2) or {}
    local joined = convert(path, 0, CHUNK_FRAMES) or {}
    vim.list_extend(joined, convert(path, 2, CHUNK_FRAMES) or {})
    vim.fn.delete(path)
    expect.equal(#whole, CHUNK_FRAMES * 2, 'frames')
    expect.deep_equal(joined, whole, 'same frames')
  end)

  spec.it('converts fewer frames at the end of a video', function()
    skip_without_tools()
    local path = make_video('testsrc=size=64x48:rate=12', 1)
    local last = convert(path, 0, CHUNK_FRAMES) or {}
    local past = convert(path, 2, CHUNK_FRAMES)
    vim.fn.delete(path)
    expect.equal(#last, FRAME_RATE, 'what is left')
    expect.deep_equal(past, {}, 'nothing past the end')
  end)

  spec.it('keeps the colors of a high definition video', function()
    skip_without_tools()
    local path = make_video(
      ('color=c=0x%02x%02x%02x:s=64x48:r=12'):format(unpack(COLOR)),
      1
    )
    local frames = convert(path, 0, 1) or {}
    vim.fn.delete(path)
    local jpeg = vim.fn.tempname() .. '.jpg'
    local file = assert(io.open(jpeg, 'wb'))
    file:write(vim.base64.decode((frames[1] or ''):match ':([^:]*)\7$'))
    file:close()
    local pixels = run {
      'ffmpeg',
      '-v',
      'error',
      '-i',
      jpeg,
      '-vf',
      'scale=in_color_matrix=bt601:in_range=full,format=rgb24',
      '-f',
      'rawvideo',
      '-',
    }
    vim.fn.delete(jpeg)
    for channel, value in ipairs(COLOR) do
      local difference = math.abs(pixels:byte(channel) - value)
      expect.truthy(difference <= COLOR_TOLERANCE, 'channel ' .. channel)
    end
  end)

  spec.it('names the reason when a video cannot be read', function()
    skip_without_tools()
    local path = vim.fn.tempname() .. '.mp4'
    vim.fn.writefile({ 'not a video' }, path)
    local frames, failure = convert(path, 0, 4)
    vim.fn.delete(path)
    expect.is_nil(frames, 'stays still')
    expect.truthy(failure and failure ~= '', 'a reason for the warning')
  end)
end)
