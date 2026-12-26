local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local config_store = require 'scaled_markdown.core.config.config_store'
local frame_pacer = require 'scaled_markdown.core.terminal.frame_pacer'
local frame_window = require 'scaled_markdown.core.image.frame_window'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local number_range = require 'scaled_markdown.core.math.number_range'
local playback_icon = require 'scaled_markdown.core.image.playback_icon'
local playback_sound = require 'scaled_markdown.core.image.playback_sound'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'
local screen_image_geometry =
  require 'scaled_markdown.core.render.screen_image_geometry'

local MIN_TICK_MS = 5
local MAX_TICK_MS = 20
local TICKS_PER_FRAME = 4
local FLASH_HOLD_MS = 500
local FLASH_FADE_MS = 700
local FLASH_STEP_MS = 60
---@type table<string, boolean>
local OVERDRAWING_MODE_PREFIXES = { c = true, r = true }

---@class AnimationProps
---@field window FrameWindowProps
---@field position FramePositionProps
---@field frame string
---@field still string
---@field due_ms number
---@field is_paused boolean
---@field is_unsent? boolean
---@field path? string
---@field on_chunk? fun()
---@field load? fun()
---@field strips? string[]
---@field flash_start_ms? number
---@field flash_due_ms? number
---@field sound? PlaybackSoundProps

---@class AnimationSourceProps
---@field window FrameWindowProps
---@field path? string
---@field on_chunk? fun()
---@field sound? SoundSourceProps
---@field is_sound_requested? boolean

---@class animation_player
local animation_player = {
  MAX_FRAME_RATE = CORE_CONSTANTS.MILLISECONDS_PER_SECOND / MIN_TICK_MS,
}

---@type table<integer, AnimationProps>
local animations_by_image_id = {}
---@type table<string, boolean>
local is_paused_by_path = {}
---@type table<string, boolean>
local is_heard_by_path = {}
---@type ScreenImagePlacementProps[]
local playing_placements = {}
---@type uv.uv_timer_t?
local timer = nil

local function stop_timer()
  if not timer then return end
  timer:stop()
  timer:close()
  timer = nil
end

---@param animation AnimationProps
---@return boolean
local function is_finished(animation)
  return animation.window.is_end(animation.position)
end

---@param animation AnimationProps
---@return boolean
local function is_stopped(animation)
  return animation.is_paused or is_finished(animation)
end

---@param animation AnimationProps
---@param now number
---@return PlaybackIcon?
---@return number
local function resolve_icon(animation, now)
  if is_stopped(animation) then return playback_icon.PLAY, 1 end
  if not animation.flash_start_ms then return nil, 0 end
  local faded_ms = now - animation.flash_start_ms - FLASH_HOLD_MS
  local opacity = 1 - math.max(0, faded_ms) / FLASH_FADE_MS
  if opacity <= 0 then
    animation.flash_start_ms = nil
    return nil, 0
  end
  animation.flash_due_ms =
    math.max(now + FLASH_STEP_MS, animation.flash_start_ms + FLASH_HOLD_MS)
  return playback_icon.PAUSE, opacity
end

---@param image_id integer
---@param animation AnimationProps
---@param now number
local function show_frame(image_id, animation, now)
  local image = graphics_image_registry.positioned(image_id)
  if not image then return end
  local icon, opacity = resolve_icon(animation, now)
  local frame = animation.frame
  image.payload = playback_icon.draw(frame, icon, opacity)
  image.strips = playback_icon.draw_strips(
    animation.strips,
    frame,
    icon == playback_icon.PLAY and icon or nil,
    opacity
  )
end

---@param animation AnimationProps
---@param now number
---@return boolean
local function is_flash_due(animation, now)
  return animation.flash_start_ms ~= nil and now >= animation.flash_due_ms
end

---@return boolean
local function is_screen_overdrawn()
  if vim.fn.pumvisible() == 1 then return true end
  return OVERDRAWING_MODE_PREFIXES[vim.api.nvim_get_mode().mode:sub(1, 1)]
    == true
end

---@return table<string, boolean>
local function collect_visible_keys()
  ---@type table<string, boolean>
  local keys = {}
  for _, placement in ipairs(screen_image_geometry.collect()) do
    keys[positioned_image_painter.entry_of(placement)] = true
  end
  return keys
end

---@param animation AnimationProps
---@param now number
---@return boolean
local function is_frame_due(animation, now)
  return now >= animation.due_ms
    and animation.window.find_next(animation.position) ~= nil
end

---@param animation AnimationProps
---@param now number
local function advance(animation, now)
  local position = animation.window.find_next(animation.position)
  if not position or now < animation.due_ms then return end
  local is_new_chunk = position.chunk ~= animation.position.chunk
  local frame, delay_ms = animation.window.read(position)
  animation.position = position
  animation.frame = frame
  animation.due_ms = math.max(now, animation.due_ms + delay_ms)
  if animation.sound and position.chunk == 1 and position.frame == 1 then
    animation.sound.rewind()
  end
  if is_new_chunk and animation.on_chunk then animation.on_chunk() end
end

---@param animation AnimationProps
---@return boolean
local function is_sounding(animation)
  return animation.sound ~= nil and animation.sound.is_requested()
end

---@param animation AnimationProps
---@param now number
---@return boolean is_leading
local function follow_sound(animation, now)
  local sound = animation.sound
  local start_ms, end_ms = animation.window.span_ms(animation.position)
  local heard_ms = sound and start_ms and sound.hear(start_ms, now)
  if not heard_ms then return false end
  animation.due_ms = now + end_ms - heard_ms
  return true
end

---@param animation AnimationProps
---@param now number
local function advance_in_time(animation, now)
  advance(animation, now)
  if not is_sounding(animation) then return end
  while follow_sound(animation, now) and is_frame_due(animation, now) do
    advance(animation, now)
  end
end

---@param animation AnimationProps
local function finish_sound(animation)
  local sound = animation.sound
  if not sound or not sound.is_requested() or not is_finished(animation) then
    return
  end
  if animation.path then is_heard_by_path[animation.path] = nil end
  local _, end_ms = animation.window.span_ms(animation.position)
  sound.finish(end_ms or 0)
end

---@param now number
---@return table<integer, boolean>
local function update_sounds(now)
  ---@type table<integer, AnimationProps>
  local sounding = {}
  for _, placement in ipairs(playing_placements) do
    local animation = animations_by_image_id[placement.image_id]
    if animation and is_sounding(animation) then
      if is_stopped(animation) then
        finish_sound(animation)
      else
        sounding[placement.image_id] = animation
      end
    end
  end
  ---@type table<integer, boolean>
  local is_held_by_image_id = {}
  if next(sounding) == nil then return is_held_by_image_id end
  ---@type table<integer, boolean>
  local is_seen_by_image_id = {}
  if not is_screen_overdrawn() then
    for _, placement in ipairs(screen_image_geometry.collect()) do
      if not placement.strip and not placement.is_hidden then
        is_seen_by_image_id[placement.image_id] = true
      end
    end
  end
  for image_id, animation in pairs(sounding) do
    if is_seen_by_image_id[image_id] then
      follow_sound(animation, now)
    else
      is_held_by_image_id[image_id] = true
      animation.sound.hold()
      animation.due_ms = math.max(animation.due_ms, now)
    end
  end
  return is_held_by_image_id
end

local function tick()
  local now = vim.uv.now()
  local is_terminal_busy = frame_pacer.is_waiting()
  local has_running = false
  local is_held_by_image_id = update_sounds(now)
  ---@type ScreenImagePlacementProps[]
  local due_placements = {}
  for _, placement in ipairs(playing_placements) do
    local animation = animations_by_image_id[placement.image_id]
    if animation and not is_stopped(animation) then
      has_running = true
      if
        not is_held_by_image_id[placement.image_id]
        and (
          is_frame_due(animation, now)
          or is_flash_due(animation, now)
          or (animation.is_unsent and not is_terminal_busy)
        )
      then
        due_placements[#due_placements + 1] = placement
      end
    end
  end
  if not has_running then
    stop_timer()
    return
  end
  if #due_placements == 0 or is_screen_overdrawn() then return end
  local visible_keys = collect_visible_keys()
  ---@type ScreenImagePlacementProps[]
  local shown_placements = {}
  ---@type table<integer, boolean>
  local is_shown_by_image_id = {}
  for _, placement in ipairs(due_placements) do
    if visible_keys[positioned_image_painter.entry_of(placement)] then
      shown_placements[#shown_placements + 1] = placement
      is_shown_by_image_id[placement.image_id] = true
    end
  end
  for image_id in pairs(is_shown_by_image_id) do
    local animation = animations_by_image_id[image_id]
    advance_in_time(animation, now)
    animation.is_unsent = is_terminal_busy
    if not is_terminal_busy then show_frame(image_id, animation, now) end
  end
  if #shown_placements > 0 and not is_terminal_busy then
    frame_pacer.send(positioned_image_painter.build_output(shown_placements))
  end
end

---@return integer
local function resolve_tick_ms()
  local frame_rate = config_store.get().videos.frame_rate --[[@as number]]
  local ticks_per_second = frame_rate * TICKS_PER_FRAME
  local tick_ms =
    math.floor(CORE_CONSTANTS.MILLISECONDS_PER_SECOND / ticks_per_second)
  return number_range.clamp(tick_ms, MIN_TICK_MS, MAX_TICK_MS)
end

local function start_timer()
  if timer then return end
  timer = vim.uv.new_timer()
  if not timer then return end
  local tick_ms = resolve_tick_ms()
  timer:start(tick_ms, tick_ms, vim.schedule_wrap(tick))
end

---@param source AnimationSourceProps
---@return PlaybackSoundProps?
local function prepare_sound(source)
  if not source.sound then return nil end
  local sound = playback_sound.new(source.sound)
  if
    source.is_sound_requested
    or (source.path and is_heard_by_path[source.path])
  then
    sound.request()
  end
  return sound
end

---@param animation AnimationProps?
local function release_sound(animation)
  if animation and animation.sound then animation.sound.release() end
end

---@param image_id integer
---@param source AnimationSourceProps
function animation_player.register(image_id, source)
  local image = graphics_image_registry.positioned(image_id)
  if not image then return end
  local prepared = animations_by_image_id[image_id]
  local now = vim.uv.now()
  ---@type FramePositionProps
  local position = { chunk = 1, frame = 1 }
  local frame, delay_ms = source.window.read(position)
  ---@type AnimationProps
  local animation = {
    window = source.window,
    position = position,
    frame = frame,
    still = prepared and prepared.still or image.payload,
    due_ms = now + delay_ms,
    is_paused = prepared and prepared.is_paused
      or animation_player.was_paused(source.path) == true,
    path = source.path,
    on_chunk = source.on_chunk,
    strips = prepared and prepared.strips or image.strips,
    flash_start_ms = prepared and prepared.flash_start_ms,
    flash_due_ms = now,
    sound = prepare_sound(source),
  }
  release_sound(prepared)
  animations_by_image_id[image_id] = animation
  show_frame(image_id, animation, now)
  positioned_image_painter.request_repaint()
end

---@param image_id integer
---@param path string?
---@param load fun()
function animation_player.prepare(image_id, path, load)
  local image = graphics_image_registry.positioned(image_id)
  if not image then return end
  ---@type AnimationProps
  local animation = {
    window = frame_window.new(false),
    position = { chunk = 1, frame = 0 },
    frame = image.payload,
    still = image.payload,
    due_ms = 0,
    is_paused = true,
    path = path,
    load = load,
    strips = image.strips,
  }
  animations_by_image_id[image_id] = animation
  show_frame(image_id, animation, vim.uv.now())
end

---@param image_id integer
---@param animation AnimationProps
local function play(image_id, animation)
  local now = vim.uv.now()
  local is_replay = is_finished(animation)
  if animation.path then is_heard_by_path[animation.path] = true end
  if animation.sound then animation.sound.request() end
  animation.due_ms = now
  if is_replay then
    release_sound(animation)
    animation.position = { chunk = 1, frame = 0 }
    advance(animation, now)
    if animation.on_chunk then animation.on_chunk() end
  end
  animation.is_paused = false
  animation.flash_start_ms = now
  show_frame(image_id, animation, now)
  local load = animation.load
  animation.load = nil
  if load then load() end
end

---@param image_id integer
---@return boolean
function animation_player.toggle(image_id)
  local animation = animations_by_image_id[image_id]
  if not animation then return false end
  local is_pausing = not is_stopped(animation)
  if animation.path then is_paused_by_path[animation.path] = is_pausing end
  if is_pausing then
    animation.is_paused = true
    animation.flash_start_ms = nil
    if animation.path then is_heard_by_path[animation.path] = nil end
    if animation.sound then animation.sound.hold() end
    show_frame(image_id, animation, vim.uv.now())
  else
    play(image_id, animation)
  end
  positioned_image_painter.request_repaint()
  return true
end

---@param image_id integer
function animation_player.flash(image_id)
  local animation = animations_by_image_id[image_id]
  if not animation or is_stopped(animation) then return end
  local now = vim.uv.now()
  animation.flash_start_ms = now
  animation.flash_due_ms = now
end

---@param path string?
---@return boolean?
function animation_player.was_paused(path)
  if not path then return nil end
  return is_paused_by_path[path]
end

---@param image_id integer
---@return integer?
function animation_player.chunk_index(image_id)
  local animation = animations_by_image_id[image_id]
  return animation and animation.position.chunk
end

---@param image_id integer
---@return number
function animation_player.late_ms(image_id)
  local animation = animations_by_image_id[image_id]
  if
    not animation
    or is_stopped(animation)
    or animation.window.find_next(animation.position)
  then
    return 0
  end
  return math.max(0, vim.uv.now() - animation.due_ms)
end

---@param image_id integer
function animation_player.stop(image_id)
  local animation = animations_by_image_id[image_id]
  if not animation then return end
  release_sound(animation)
  animations_by_image_id[image_id] = nil
  local image = graphics_image_registry.positioned(image_id)
  if image then
    image.payload = animation.still
    image.strips = animation.strips
  end
  positioned_image_painter.request_repaint()
end

---@param image_id integer
function animation_player.forget(image_id)
  release_sound(animations_by_image_id[image_id])
  animations_by_image_id[image_id] = nil
end

---@param image_id integer
---@return boolean
function animation_player.is_animated(image_id)
  return animations_by_image_id[image_id] ~= nil
end

---@param screen_placements ScreenImagePlacementProps[]
function animation_player.on_painted(screen_placements)
  playing_placements = {}
  ---@type table<integer, boolean>
  local is_playing_by_image_id = {}
  for _, placement in ipairs(screen_placements) do
    if not placement.strip and animations_by_image_id[placement.image_id] then
      playing_placements[#playing_placements + 1] = placement
      is_playing_by_image_id[placement.image_id] = true
    end
  end
  for image_id, animation in pairs(animations_by_image_id) do
    if not is_playing_by_image_id[image_id] then release_sound(animation) end
  end
  if #playing_placements > 0 then
    start_timer()
  else
    stop_timer()
  end
end

function animation_player.reset()
  stop_timer()
  for _, animation in pairs(animations_by_image_id) do
    release_sound(animation)
  end
  playing_placements = {}
  animations_by_image_id = {}
  is_paused_by_path = {}
  is_heard_by_path = {}
end

return animation_player
