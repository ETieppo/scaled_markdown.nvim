local animation_player = require 'scaled_markdown.core.image.animation_player'
local expect = require 'harness.assertions'
local frame_window = require 'scaled_markdown.core.image.frame_window'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local motion_encoding = require 'helpers.motion_encoding'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local video_frames = require 'scaled_markdown.core.image.video_frames'
local video_stream = require 'scaled_markdown.core.image.video_stream'

local KEY = '/clip.mp4'
local POSTER = 'poster'
local CHUNK_FRAMES = 12
local MEGABYTE = 1024 * 1024
local MAX_TOTAL_BYTES = 64 * MEGABYTE

---@class StreamFixtureProps
---@field art ImageArtProps
---@field window FrameWindowProps
---@field pull fun()
---@field start_count integer
---@field failures (string|false)[]

---@type VideoFramesProps[]
local requests = {}
local playing_chunk = 1
local late_ms = 0

---@param is_looping boolean
---@param frame_rate? number
---@return StreamFixtureProps
local function start(is_looping, frame_rate)
  local encode = motion_encoding.props(KEY, 'mov', true)
  encode.video_frame_rate = frame_rate or encode.video_frame_rate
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
  image_cache.store(KEY, art)
  ---@type StreamFixtureProps
  local fixture = {
    art = art,
    window = frame_window.new(is_looping),
    pull = function() end,
    start_count = 0,
    failures = {},
  }
  video_stream.start {
    key = KEY,
    art = art,
    encode = encode,
    window = fixture.window,
    on_start = function(pull)
      fixture.pull = pull
      fixture.start_count = fixture.start_count + 1
    end,
    on_failure = function(failure)
      table.insert(fixture.failures, failure or false)
    end,
  }
  return fixture
end

---@param request_index integer
---@param frame_count? integer
---@param frame_bytes? integer
local function answer(request_index, frame_count, frame_bytes)
  local request = requests[request_index]
  local frame = string.rep('x', frame_bytes or 1)
  ---@type string[]
  local frames = {}
  for index = 1, frame_count or request.span.frame_count do
    frames[index] = frame
  end
  request.on_done(frames, nil)
end

---@return number[]
local function list_starts()
  ---@type number[]
  local starts = {}
  for index, request in ipairs(requests) do
    starts[index] = request.span.start_seconds
  end
  return starts
end

spec.describe('video_stream', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain' }
    image_cache.clear()
    requests = {}
    playing_chunk = 1
    late_ms = 0
    stub.replace(
      video_frames,
      'convert',
      ---@param request VideoFramesProps
      function(request) requests[#requests + 1] = request end
    )
    stub.replace(
      animation_player,
      'chunk_index',
      function() return playing_chunk end
    )
    stub.replace(animation_player, 'late_ms', function() return late_ms end)
  end)
  spec.after_each(function() image_cache.clear() end)

  spec.it('reads a little ahead and then waits for the player', function()
    local stream = start(true)
    expect.deep_equal(list_starts(), { 0, 1 }, 'two at once')
    answer(1)
    expect.deep_equal(list_starts(), { 0, 1, 2 }, 'third')
    answer(2)
    answer(3)
    stream.pull()
    expect.equal(#requests, 3, 'far enough ahead')
    playing_chunk = 2
    stream.pull()
    expect.deep_equal(list_starts(), { 0, 1, 2, 3 }, 'one more')
  end)

  spec.it('starts once its first chunk is there', function()
    local stream = start(true)
    answer(2)
    expect.equal(stream.start_count, 0, 'second chunk first')
    answer(1)
    answer(3)
    expect.equal(stream.start_count, 1, 'started once')
  end)

  spec.it('loops a short video from memory', function()
    local stream = start(true)
    answer(1)
    answer(2, 3)
    answer(3, 0)
    for _, chunk in ipairs { 2, 1, 2, 1 } do
      playing_chunk = chunk
      stream.pull()
    end
    expect.equal(#requests, 3, 'nothing converted again')
  end)

  spec.it('drops what has played to stay within its memory', function()
    local stream = start(true)
    local answered = 0
    for chunk = 1, 12 do
      playing_chunk = chunk
      stream.pull()
      while answered < #requests do
        answered = answered + 1
        answer(answered, CHUNK_FRAMES, MEGABYTE)
      end
      expect.truthy(
        stream.window.byte_count() <= MAX_TOTAL_BYTES,
        'within its memory at chunk ' .. chunk
      )
      expect.truthy(stream.window.has(chunk), 'plays chunk ' .. chunk)
    end
    expect.truthy(stream.window.has(1), 'keeps the start for the next loop')
    local _, cached_bytes = image_cache.usage()
    expect.equal(
      cached_bytes,
      stream.window.byte_count() + #POSTER,
      'bytes counted'
    )
  end)

  spec.it('reads less far ahead when its frames are large', function()
    start(true)
    answer(1, CHUNK_FRAMES, 6 * MEGABYTE)
    expect.deep_equal(list_starts(), { 0, 1 }, 'only the next chunk')
  end)

  spec.it('plays fewer frames a second when it cannot keep up', function()
    local stream = start(true)
    answer(1)
    late_ms = 1000
    answer(2)
    late_ms = 0
    answer(3)
    playing_chunk = 2
    stream.pull()
    local span = requests[4].span
    expect.equal(span.start_seconds, 3, 'goes on where it was')
    expect.truthy(math.abs(span.frame_rate - 5.4) < 0.01, 'half, with margin')
    expect.equal(span.frame_count, CHUNK_FRAMES, 'frames')
  end)

  spec.it('plays no faster than the player can show', function()
    start(true, animation_player.MAX_FRAME_RATE * 2)
    expect.equal(
      requests[1].span.frame_rate,
      animation_player.MAX_FRAME_RATE,
      'frame rate'
    )
  end)

  spec.it('shows each frame for its exact time', function()
    local stream = start(true, 60)
    answer(1)
    local _, delay_ms = stream.window.read { chunk = 1, frame = 1 }
    expect.truthy(math.abs(delay_ms - 1000 / 60) < 0.01, 'not rounded')
  end)

  spec.it('is not late before it has started', function()
    start(true)
    late_ms = 2000
    answer(1)
    expect.equal(requests[3].span.frame_rate, 12, 'full rate')
  end)

  spec.it('stays still when a video has a single frame', function()
    local stream = start(true)
    answer(1, 1)
    expect.deep_equal(stream.failures, { false }, 'no reason to warn about')
    answer(2, 0)
    expect.equal(#requests, 2, 'nothing more converted')
  end)

  spec.it('stops when a conversion fails', function()
    local stream = start(true)
    answer(1)
    requests[2].on_done(nil, 'disk full')
    answer(3)
    expect.deep_equal(stream.failures, { 'disk full' }, 'reason')
    expect.equal(#requests, 3, 'nothing more converted')
  end)

  spec.it('stops when its picture is no longer kept', function()
    local stream = start(true)
    expect.truthy(requests[1].is_wanted(), 'wanted')
    image_cache.clear()
    expect.falsy(requests[1].is_wanted(), 'not wanted')
    answer(1)
    expect.equal(#requests, 2, 'nothing more converted')
    expect.equal(stream.start_count, 0, 'not played')
  end)
end)
