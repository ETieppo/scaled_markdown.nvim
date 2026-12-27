local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local animation_player = require 'scaled_markdown.core.image.animation_player'
local frame_encoding = require 'scaled_markdown.core.image.frame_encoding'
local frame_window = require 'scaled_markdown.core.image.frame_window'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local video_decoder = require 'scaled_markdown.core.image.video_decoder'
local video_frames = require 'scaled_markdown.core.image.video_frames'

local CHUNK_FRAMES = 12
local MAX_CONVERTING = 2
local REQUIRED_CHUNKS = 2
local MIN_FRAME_RATE = 1
local CATCH_UP_RATIO = 0.9

---@class VideoChunkSpanProps
---@field start_seconds number
---@field seconds number

---@class VideoStreamProps
---@field key string
---@field art ImageArtProps
---@field encode MotionEncodeProps
---@field window FrameWindowProps
---@field on_start fun(pull: fun())
---@field on_failure fun(failure: string?)

---@class VideoStreamStateProps
---@field props VideoStreamProps
---@field decoder VideoDecoderProps
---@field frame_rate number
---@field spans VideoChunkSpanProps[]
---@field is_converting table<integer, boolean>
---@field converting_count integer
---@field is_started boolean
---@field is_stopped boolean

---@class video_stream
local video_stream = {}

---@param stream VideoStreamStateProps
---@return integer
local function current_chunk(stream)
  return animation_player.chunk_index(stream.props.art.positioned_image_id) or 1
end

---@param stream VideoStreamStateProps
---@return boolean
local function is_wanted(stream)
  return not stream.is_stopped
    and image_cache.holds(stream.props.key, stream.props.art)
end

---@param stream VideoStreamStateProps
---@param index integer
---@return VideoSpanProps
local function plan_span(stream, index)
  local planned = stream.spans[index]
  if not planned then
    local previous = stream.spans[index - 1]
    planned = {
      start_seconds = previous and previous.start_seconds + previous.seconds
        or 0,
      seconds = CHUNK_FRAMES / stream.frame_rate,
    }
    stream.spans[index] = planned
  end
  local wanted_frames =
    number_rounding.round(planned.seconds * stream.frame_rate)
  local frame_count = math.max(1, math.min(CHUNK_FRAMES, wanted_frames))
  return {
    start_seconds = planned.start_seconds,
    frame_rate = frame_count / planned.seconds,
    frame_count = frame_count,
  }
end

---@param stream VideoStreamStateProps
---@param span VideoSpanProps
local function slow_down_when_late(stream, span)
  local late_ms = animation_player.late_ms(stream.props.art.positioned_image_id)
  if late_ms == 0 then return end
  local seconds = span.frame_count / span.frame_rate
  local kept_up_rate = span.frame_count
    / (seconds + late_ms / CORE_CONSTANTS.MILLISECONDS_PER_SECOND)
  stream.frame_rate = math.max(
    MIN_FRAME_RATE,
    math.min(stream.frame_rate, kept_up_rate * CATCH_UP_RATIO)
  )
end

---@param stream VideoStreamStateProps
---@param index integer
---@param chunk FrameChunkProps
local function store(stream, index, chunk)
  local props = stream.props
  local added_bytes = frame_window.count_bytes(chunk.frames)
  local free_bytes = image_cache.reserve_bytes(props.key, added_bytes)
  while
    added_bytes > free_bytes
    or props.window.byte_count() + added_bytes
      > frame_encoding.MAX_TOTAL_BYTES
  do
    local freed_bytes = props.window.evict(current_chunk(stream))
    if not freed_bytes then break end
    image_cache.add_bytes(props.art, -freed_bytes)
    free_bytes = free_bytes + freed_bytes
  end
  props.window.put(index, chunk)
  image_cache.add_bytes(props.art, added_bytes)
end

---@param stream VideoStreamStateProps
---@param index integer
---@param span VideoSpanProps
---@param frames string[]
local function receive(stream, index, span, frames)
  if #frames < span.frame_count then
    stream.props.window.finish(#frames > 0 and index or index - 1)
  end
  if #frames == 0 then return end
  if stream.is_started then slow_down_when_late(stream, span) end
  local frame_ms = CORE_CONSTANTS.MILLISECONDS_PER_SECOND / span.frame_rate
  ---@type number[]
  local delays_ms = {}
  for frame = 1, #frames do
    delays_ms[frame] = frame_ms
  end
  store(stream, index, {
    frames = frames,
    delays_ms = delays_ms,
    start_ms = span.start_seconds * CORE_CONSTANTS.MILLISECONDS_PER_SECOND,
    frame_ms = frame_ms,
  })
  if stream.is_started or not stream.props.window.has(1) then return end
  stream.is_started = true
  stream.props.on_start(function() video_stream.pull(stream) end)
end

---@param stream VideoStreamStateProps
---@param index integer
local function convert(stream, index)
  local span = plan_span(stream, index)
  stream.is_converting[index] = true
  stream.converting_count = stream.converting_count + 1
  video_frames.convert {
    encode = stream.props.encode,
    span = span,
    decoder = stream.decoder,
    is_wanted = function() return is_wanted(stream) end,
    on_done = function(frames, failure)
      stream.is_converting[index] = nil
      stream.converting_count = stream.converting_count - 1
      if not is_wanted(stream) then return end
      if not frames or (index == 1 and #frames < 2) then
        stream.is_stopped = true
        stream.props.on_failure(failure)
        return
      end
      receive(stream, index, span, frames)
      video_stream.pull(stream)
    end,
  }
end

---@param stream VideoStreamStateProps
function video_stream.pull(stream)
  if not is_wanted(stream) then return end
  local window = stream.props.window
  for order, index in ipairs(window.list_upcoming(current_chunk(stream))) do
    if stream.converting_count >= MAX_CONVERTING then return end
    local has_room = order <= REQUIRED_CHUNKS
      or window.byte_count() < frame_encoding.MAX_TOTAL_BYTES
    if
      has_room
      and not window.has(index)
      and not stream.is_converting[index]
    then
      convert(stream, index)
    end
  end
end

---@param props VideoStreamProps
function video_stream.start(props)
  video_stream.pull {
    props = props,
    decoder = video_decoder.new(),
    frame_rate = math.min(
      props.encode.video_frame_rate,
      animation_player.MAX_FRAME_RATE
    ),
    spans = {},
    is_converting = {},
    converting_count = 0,
    is_started = false,
    is_stopped = false,
  }
end

return video_stream
