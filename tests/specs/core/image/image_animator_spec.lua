local animated_image_frames =
  require 'scaled_markdown.core.image.animated_image_frames'
local animation_player = require 'scaled_markdown.core.image.animation_player'
local expect = require 'harness.assertions'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_animator = require 'scaled_markdown.core.image.image_animator'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local video_stream = require 'scaled_markdown.core.image.video_stream'

local BYTE_BUDGET = 128 * 1024 * 1024
local POSTER = 'poster'

---@type table<string, fun(chunk: FrameChunkProps?, failure: string?)>
local listener_by_path = {}

---@param path string
---@param is_video? boolean
---@return ImageArtProps
local function start(path, is_video)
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
      is_video = is_video == true,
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
      animated_image_frames,
      'encode',
      ---@param props MotionEncodeProps
      ---@param on_done fun(chunk: FrameChunkProps?, failure: string?)
      function(props, on_done) listener_by_path[props.path] = on_done end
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
      }, nil)
    end
    image_demand.clear(buf)
    local count, bytes = image_cache.usage()
    expect.equal(count, 2, 'both kept')
    expect.truthy(bytes <= BYTE_BUDGET, 'within the budget')
  end)

  spec.it('frees the frames of a video that fails partway', function()
    ---@type VideoStreamProps?
    local stream = nil
    stub.replace(
      video_stream,
      'start',
      ---@param props VideoStreamProps
      function(props) stream = props end
    )
    local art = start('/clip.mp4', true)
    local _, still_bytes = image_cache.usage()
    assert(stream)
    stream.window.put(1, { frames = { 'one', 'two' }, delays_ms = { 9, 9 } })
    image_cache.add_bytes(art, stream.window.byte_count())
    stream.on_start(function() end)
    expect.truthy(
      animation_player.is_animated(art.positioned_image_id),
      'playing'
    )
    stub.replace(vim, 'notify', function() end)
    stream.on_failure 'disk full'
    local _, failed_bytes = image_cache.usage()
    expect.equal(failed_bytes, still_bytes, 'frames freed')
    expect.falsy(animation_player.is_animated(art.positioned_image_id), 'still')
  end)
end)
