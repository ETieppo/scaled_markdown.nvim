local config_store = require 'scaled_markdown.core.config.config_store'
local executable_lookup =
  require 'scaled_markdown.core.process.executable_lookup'
local image_animator = require 'scaled_markdown.core.image.image_animator'
local image_source = require 'scaled_markdown.core.image.image_source'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

---@class image_motion
local image_motion = {}

---@param request ImageRequestProps
---@return boolean
function image_motion.is_moving(request)
  local images = config_store.get().images --[[@as ImagesProps]]
  return request.motion ~= nil
    and images.animate == true
    and not terminal_capability.keeps_pictures_still()
end

---@param request ImageRequestProps
---@return SoundSourceProps?
local function resolve_sound(request)
  local sound = config_store.get().videos.sound --[[@as VideoSoundProps]]
  local source = request.source
  if
    not sound.enabled
    or request.motion.muted
    or not image_source.is_video(source.path)
    or not executable_lookup.exists_cached(sound.command)
  then
    return nil
  end
  return { command = sound.command, path = source.path, reader = source.reader }
end

---@param key string
---@param request ImageRequestProps
---@param art ImageArtProps
---@param on_ready fun()
function image_motion.start(key, request, art, on_ready)
  local images = config_store.get().images --[[@as ImagesProps]]
  local videos = config_store.get().videos --[[@as VideosProps]]
  local source = request.source
  local image_id = art.transmitted_image_id
  image_animator.start {
    key = key,
    art = art,
    motion = request.motion --[[@as MotionProps]],
    encode = {
      path = source.path,
      reader = source.reader,
      is_video = image_source.is_video(source.path),
      is_jpeg = terminal_capability.shows_jpeg(),
      image_id = image_id,
      width = art.width,
      height = art.height,
      background = image_id and magick_source.TRANSPARENT
        or terminal_image_background.resolve(),
      magick = images.command,
      ffmpeg = videos.ffmpeg --[[@as string]],
      video_frame_rate = videos.frame_rate --[[@as number]],
    },
    sound = resolve_sound(request),
    on_ready = on_ready,
  }
end

return image_motion
