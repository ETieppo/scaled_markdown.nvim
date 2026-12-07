local animation_player = require 'scaled_markdown.core.image.animation_player'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local image_cache = require 'scaled_markdown.core.image.image_cache'
local motion_frames = require 'scaled_markdown.core.image.motion_frames'

local STILL_OUTCOME = 'stays still'

---@class MotionProps
---@field loop boolean
---@field autoplay boolean
---@field is_fullscreen? boolean

---@class ImageAnimatorProps
---@field key string
---@field art ImageArtProps
---@field motion MotionProps
---@field encode MotionEncodeProps
---@field on_ready fun()

---@class image_animator
local image_animator = {}

---@param frames string[]
---@return integer
local function count_bytes(frames)
  local byte_count = 0
  for _, frame in ipairs(frames) do
    byte_count = byte_count + #frame
  end
  return byte_count
end

---@param frames string[]
---@param byte_limit integer
---@return string[]
local function frames_within(frames, byte_limit)
  ---@type string[]
  local kept = {}
  local byte_count = 0
  for _, frame in ipairs(frames) do
    byte_count = byte_count + #frame
    if byte_count > byte_limit then break end
    kept[#kept + 1] = frame
  end
  return kept
end

---@param props ImageAnimatorProps
---@return string?
local function choice_path(props)
  if props.motion.is_fullscreen then return nil end
  return props.encode.path
end

---@param props ImageAnimatorProps
local function load(props)
  local art = props.art
  local image_id = art.positioned_image_id
  local is_playing = false
  local frame_bytes = 0

  ---@param failure string?
  ---@return boolean
  local function fail(failure)
    if failure then
      conversion_warning.report(props.encode.path, STILL_OUTCOME, failure)
    end
    animation_player.stop(image_id)
    image_cache.add_bytes(art, -frame_bytes)
    frame_bytes = 0
    props.on_ready()
    return false
  end

  ---@param motion MotionFramesProps
  ---@return boolean
  local function add(motion)
    local byte_limit =
      image_cache.reserve_bytes(props.key, count_bytes(motion.frames))
    local frames = frames_within(motion.frames, byte_limit)
    local delays_ms = vim.list_slice(motion.delays_ms, 1, #frames)
    local is_truncated = #frames < #motion.frames
    local is_complete = motion.is_complete or is_truncated
    local is_first = not is_playing
    if is_playing then
      animation_player.append(image_id, frames, delays_ms, is_complete)
    else
      animation_player.register(
        image_id,
        frames,
        delays_ms,
        props.motion.loop,
        is_complete,
        choice_path(props)
      )
      is_playing = true
    end
    if not animation_player.is_animated(image_id) then return false end
    local byte_count = count_bytes(frames)
    frame_bytes = frame_bytes + byte_count
    image_cache.add_bytes(art, byte_count)
    if is_first then props.on_ready() end
    return not is_truncated
  end

  motion_frames.encode(props.encode, function(motion, failure)
    if not image_cache.holds(props.key, art) then return false end
    if not motion then return fail(failure) end
    return add(motion)
  end)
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
