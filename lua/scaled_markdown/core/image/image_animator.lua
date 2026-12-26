local animated_image_frames =
  require 'scaled_markdown.core.image.animated_image_frames'
local animation_player = require 'scaled_markdown.core.image.animation_player'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local frame_window = require 'scaled_markdown.core.image.frame_window'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local video_stream = require 'scaled_markdown.core.image.video_stream'

local STILL_OUTCOME = 'stays still'

---@class MotionProps
---@field loop boolean
---@field autoplay boolean
---@field muted? boolean
---@field is_fullscreen? boolean

---@class ImageAnimatorProps
---@field key string
---@field art ImageArtProps
---@field motion MotionProps
---@field encode MotionEncodeProps
---@field sound? SoundSourceProps
---@field on_ready fun()

---@class image_animator
local image_animator = {}

---@param chunk FrameChunkProps
---@param byte_limit integer
---@return FrameChunkProps
local function chunk_within(chunk, byte_limit)
  ---@type string[]
  local frames = {}
  local byte_count = 0
  for _, frame in ipairs(chunk.frames) do
    byte_count = byte_count + #frame
    if byte_count > byte_limit then break end
    frames[#frames + 1] = frame
  end
  return {
    frames = frames,
    delays_ms = vim.list_slice(chunk.delays_ms, 1, #frames),
  }
end

---@param props ImageAnimatorProps
---@return string?
local function choice_path(props)
  if props.motion.is_fullscreen then return nil end
  return props.encode.path
end

---@param props ImageAnimatorProps
---@param window FrameWindowProps
---@param on_chunk? fun()
local function play(props, window, on_chunk)
  animation_player.register(props.art.positioned_image_id, {
    window = window,
    path = choice_path(props),
    on_chunk = on_chunk,
    sound = props.sound,
    is_sound_requested = props.motion.is_fullscreen,
  })
  props.on_ready()
end

---@param props ImageAnimatorProps
---@param still_bytes integer
---@param failure string?
local function keep_still(props, still_bytes, failure)
  if failure then
    conversion_warning.report(props.encode.path, STILL_OUTCOME, failure)
  end
  animation_player.stop(props.art.positioned_image_id)
  image_cache.add_bytes(props.art, still_bytes - props.art.byte_count)
  props.on_ready()
end

---@param props ImageAnimatorProps
---@param window FrameWindowProps
---@param on_failure fun(failure: string?)
local function load_animated_image(props, window, on_failure)
  animated_image_frames.encode(props.encode, function(chunk, failure)
    if not image_cache.holds(props.key, props.art) then return end
    if not chunk then
      on_failure(failure)
      return
    end
    local byte_limit = image_cache.reserve_bytes(
      props.key,
      frame_window.count_bytes(chunk.frames)
    )
    local fitting = chunk_within(chunk, byte_limit)
    if #fitting.frames < 2 then
      on_failure(nil)
      return
    end
    window.put(1, fitting)
    window.finish(1)
    image_cache.add_bytes(props.art, window.byte_count())
    play(props, window)
  end)
end

---@param props ImageAnimatorProps
local function load(props)
  local window = frame_window.new(props.motion.loop)
  local still_bytes = props.art.byte_count

  ---@param failure string?
  local function on_failure(failure) keep_still(props, still_bytes, failure) end

  if not props.encode.is_video then
    load_animated_image(props, window, on_failure)
    return
  end
  video_stream.start {
    key = props.key,
    art = props.art,
    encode = props.encode,
    window = window,
    on_start = function(pull) play(props, window, pull) end,
    on_failure = on_failure,
  }
end

---@param props ImageAnimatorProps
function image_animator.start(props)
  local path = choice_path(props)
  local is_paused = animation_player.was_paused(path)
  if is_paused == nil then is_paused = not props.motion.autoplay end
  if not props.encode.is_video or not is_paused then
    load(props)
    return
  end
  animation_player.prepare(
    props.art.positioned_image_id,
    path,
    function() load(props) end
  )
end

return image_animator
