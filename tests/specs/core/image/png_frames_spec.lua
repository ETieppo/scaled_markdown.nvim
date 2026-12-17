local animated_image_frames =
  require 'scaled_markdown.core.image.animated_image_frames'
local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local motion_encoding = require 'helpers.motion_encoding'
local spec = require 'harness.spec'
local video_frames = require 'scaled_markdown.core.image.video_frames'

local WAIT_MS = 10000
local IMAGE_ID = 4242
local PNG_SIGNATURE = '\137PNG'
local FRAME_RATE = 12
local CLEAR_ALPHA = '0'

---@param tool string
local function skip_without(tool)
  spec.skip_unless(
    environment.has_executables { tool },
    environment.missing_reason { tool }
  )
end

---@param path string
---@param reader string
---@param is_video boolean
---@return MotionEncodeProps
local function encode_props(path, reader, is_video)
  local props = motion_encoding.props(path, reader, is_video)
  props.image_id = IMAGE_ID
  props.background = 'none'
  return props
end

---@param start fun(on_done: fun(result: any))
---@return any
local function wait_for(start)
  local result, is_done = nil, false
  start(function(value)
    result, is_done = value, true
  end)
  vim.wait(WAIT_MS, function() return is_done end)
  return result
end

---@param frame string
---@return string
local function read_png(frame)
  ---@type string[]
  local chunks = {}
  for chunk in frame:gmatch '\27_G[^;]*;([^\27]*)\27\\' do
    chunks[#chunks + 1] = chunk
  end
  return vim.base64.decode(table.concat(chunks))
end

---@param frame string
local function expect_frame(frame)
  expect.deep_equal(
    { kitty_frame.read(frame) },
    { IMAGE_ID, motion_encoding.WIDTH, motion_encoding.HEIGHT },
    'frame'
  )
  expect.equal(read_png(frame):sub(1, #PNG_SIGNATURE), PNG_SIGNATURE, 'png')
end

spec.describe('png_frames', function()
  spec.it('edit the picture with each frame of a video', function()
    skip_without 'ffmpeg'
    local path = vim.fn.tempname() .. '.mp4'
    local source = 'testsrc=size=64x48:rate=' .. FRAME_RATE
    vim
      .system({
        'ffmpeg',
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        source,
        '-t',
        '1',
        '-pix_fmt',
        'yuv420p',
        path,
      })
      :wait()
    local frames = wait_for(function(on_done)
      video_frames.convert {
        encode = encode_props(path, 'mov', true),
        span = {
          start_seconds = 0,
          frame_rate = FRAME_RATE,
          frame_count = FRAME_RATE * 2,
        },
        is_wanted = function() return true end,
        on_done = on_done,
      }
    end) or {}
    vim.fn.delete(path)
    expect.equal(#frames, FRAME_RATE, 'what the video has')
    expect_frame(frames[1])
  end)

  spec.it('keep the transparency of an animated image', function()
    skip_without 'magick'
    local path = vim.fn.tempname() .. '.gif'
    vim
      .system({
        'magick',
        '-delay',
        '20',
        '-size',
        ('%dx%d'):format(motion_encoding.WIDTH, motion_encoding.HEIGHT),
        'xc:none',
        'xc:red',
        path,
      })
      :wait()
    local chunk = wait_for(
      function(on_done)
        animated_image_frames.encode(encode_props(path, 'gif', false), on_done)
      end
    ) or {}
    vim.fn.delete(path)
    expect.deep_equal(chunk.delays_ms, { 200, 200 }, 'delays')
    expect_frame(chunk.frames[1])
    local alpha = vim
      .system({
        'magick',
        'png:-',
        '-format',
        '%[fx:p{0,0}.a]',
        'info:',
      }, { stdin = read_png(chunk.frames[1]) })
      :wait()
    expect.equal(alpha.stdout, CLEAR_ALPHA, 'clear')
  end)
end)
