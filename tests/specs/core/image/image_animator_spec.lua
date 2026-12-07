local animation_player = require 'scaled_markdown.core.image.animation_player'
local expect = require 'harness.assertions'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_animator = require 'scaled_markdown.core.image.image_animator'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local motion_frames = require 'scaled_markdown.core.image.motion_frames'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local BYTE_BUDGET = 128 * 1024 * 1024
local POSTER = 'poster'

---@type table<string, MotionUpdateListener>
local listener_by_path = {}

---@param path string
---@return ImageArtProps
local function start(path)
  ---@type ImageArtProps
  local art = {
    positioned_image_id = graphics_image_registry.register_positioned(
      POSTER,
      4,
      2
    ),
    columns = 4,
    rows = 2,
    byte_count = #POSTER,
    width = 40,
    height = 40,
  }
  image_cache.store(path, art)
  image_animator.start {
    key = path,
    art = art,
    motion = { loop = true, autoplay = true },
    encode = {
      path = path,
      reader = 'gif',
      is_video = false,
      width = art.width,
      height = art.height,
      background = '#000000',
      magick = 'magick',
      ffmpeg = 'ffmpeg',
      video_frame_rate = 12,
    },
    on_ready = function() end,
  }
  return art
end

spec.describe('image_animator', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain' }
    image_cache.clear()
    listener_by_path = {}
    stub.replace(
      motion_frames,
      'encode',
      ---@param props MotionEncodeProps
      ---@param on_update MotionUpdateListener
      function(props, on_update) listener_by_path[props.path] = on_update end
    )
  end)
  spec.after_each(function()
    image_cache.clear()
    animation_player.reset()
  end)

  spec.it('keeps pictures on screen when animations fill the cache', function()
    local frame = string.rep('x', 40 * 1024 * 1024)
    local buf = vim.api.nvim_get_current_buf()
    for _, path in ipairs { '/first.gif', '/second.gif' } do
      image_demand.add(buf, path)
      start(path)
      listener_by_path[path]({
        frames = { frame, frame },
        delays_ms = { 100, 100 },
        is_complete = true,
      }, nil)
    end
    image_demand.clear(buf)
    local count, bytes = image_cache.usage()
    expect.equal(count, 2, 'both kept')
    expect.truthy(bytes <= BYTE_BUDGET, 'within the budget')
  end)

  spec.it('frees the frames of an animation that fails partway', function()
    start '/clip.gif'
    local _, still_bytes = image_cache.usage()
    listener_by_path['/clip.gif']({
      frames = { 'one', 'two' },
      delays_ms = { 100, 100 },
      is_complete = false,
    }, nil)
    local _, playing_bytes = image_cache.usage()
    expect.equal(playing_bytes, still_bytes + 6, 'frames counted')
    stub.replace(vim, 'notify', function() end)
    listener_by_path['/clip.gif'](nil, 'disk full')
    local _, failed_bytes = image_cache.usage()
    expect.equal(failed_bytes, still_bytes, 'frames freed')
  end)
end)
