local animated_image_frames =
  require 'scaled_markdown.core.image.animated_image_frames'
local expect = require 'harness.assertions'
local motion_encoding = require 'helpers.motion_encoding'
local motion_frames = require 'scaled_markdown.core.image.motion_frames'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local video_frames = require 'scaled_markdown.core.image.video_frames'

---@param is_complete boolean
---@return MotionFramesProps
local function motion_of_one_frame(is_complete)
  return { frames = { 'one' }, delays_ms = { 100 }, is_complete = is_complete }
end

---@param is_wanted boolean
---@return string directory
---@return MotionUpdateListener
local function start_video(is_wanted)
  local directory = ''
  ---@type MotionUpdateListener
  local update = function() end
  stub.replace(
    video_frames,
    'encode',
    ---@param encode_directory string
    ---@param on_update MotionUpdateListener
    function(_, encode_directory, on_update)
      directory = encode_directory
      update = on_update
    end
  )
  motion_frames.encode(
    motion_encoding.props('/clip.mp4', 'mov', true),
    function() return is_wanted end
  )
  return directory, update
end

---@param directory string
---@return boolean
local function exists(directory) return vim.fn.isdirectory(directory) == 1 end

spec.describe('motion_frames', function()
  spec.it('reads an animated image with its own encoder', function()
    local is_called = false
    stub.replace(
      animated_image_frames,
      'encode',
      function() is_called = true end
    )
    motion_frames.encode(
      motion_encoding.props('/cat.gif', 'gif', false),
      function() return true end
    )
    expect.truthy(is_called, 'called')
  end)

  spec.it('keeps its files until the last frames arrive', function()
    local directory, update = start_video(true)
    update(motion_of_one_frame(false), nil)
    expect.truthy(exists(directory), 'kept')
    update(motion_of_one_frame(true), nil)
    expect.falsy(exists(directory), 'removed')
  end)

  spec.it('removes its files when the frames are not wanted', function()
    local directory, update = start_video(false)
    expect.equal(update(motion_of_one_frame(false), nil), false, 'told to stop')
    expect.falsy(exists(directory), 'removed')
  end)

  spec.it('removes its files when it fails', function()
    local directory, update = start_video(true)
    update(nil, 'disk full')
    expect.falsy(exists(directory), 'removed')
  end)
end)
