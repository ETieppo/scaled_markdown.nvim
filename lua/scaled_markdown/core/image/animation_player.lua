local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local playback_icon = require 'scaled_markdown.core.image.playback_icon'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'
local screen_image_geometry =
  require 'scaled_markdown.core.render.screen_image_geometry'

local TICK_MS = 20
local MIN_FRAME_DELAY_MS = 20
local FLASH_HOLD_MS = 500
local FLASH_FADE_MS = 700
local FLASH_STEP_MS = 60
local PLACEMENT_KEY_FORMAT = '%d@%d,%d'
---@type table<string, boolean>
local OVERDRAWING_MODE_PREFIXES = { c = true, r = true }

---@class AnimationProps
---@field frames string[]
---@field delays_ms integer[]
---@field loop boolean
---@field index integer
---@field due_ms number
---@field is_complete boolean
---@field is_paused boolean
---@field path? string
---@field load? fun()
---@field strips? string[]
---@field flash_start_ms? number
---@field flash_due_ms? number

---@class animation_player
local animation_player = {}

---@type table<integer, AnimationProps>
local animations_by_image_id = {}
---@type table<string, boolean>
local is_paused_by_path = {}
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
  return not animation.loop
    and animation.is_complete
    and animation.index == #animation.frames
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
  animation.flash_due_ms = now + FLASH_STEP_MS
  return playback_icon.PAUSE, opacity
end

---@param image_id integer
---@param animation AnimationProps
---@param now number
local function show_frame(image_id, animation, now)
  local image = graphics_image_registry.positioned(image_id)
  if not image then return end
  local icon, opacity = resolve_icon(animation, now)
  local frame = animation.frames[animation.index]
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

---@param animation AnimationProps
---@return boolean
local function is_waiting_for_frames(animation)
  return not animation.is_complete and animation.index == #animation.frames
end

---@param delays_ms integer[]
---@return integer[]
local function clamp_delays(delays_ms)
  ---@type integer[]
  local delays = {}
  for index = 1, #delays_ms do
    delays[index] = math.max(MIN_FRAME_DELAY_MS, delays_ms[index])
  end
  return delays
end

---@param placement ScreenImagePlacementProps
---@return string
local function placement_key(placement)
  return PLACEMENT_KEY_FORMAT:format(
    placement.image_id,
    placement.screen_row,
    placement.screen_col
  )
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
    if not placement.strip then keys[placement_key(placement)] = true end
  end
  return keys
end

---@param animation AnimationProps
---@param now number
---@return boolean
local function is_frame_due(animation, now)
  return now >= animation.due_ms and not is_waiting_for_frames(animation)
end

---@param animation AnimationProps
---@param now number
local function advance(animation, now)
  if not is_frame_due(animation, now) then return end
  animation.index = animation.index % #animation.frames + 1
  animation.due_ms =
    math.max(now, animation.due_ms + animation.delays_ms[animation.index])
end

local function tick()
  local now = vim.uv.now()
  ---@type table<integer, boolean>
  local is_due_by_image_id = {}
  local has_running = false
  local has_due = false
  for _, placement in ipairs(playing_placements) do
    local animation = animations_by_image_id[placement.image_id]
    if animation and not is_stopped(animation) then
      has_running = true
      if is_due_by_image_id[placement.image_id] == nil then
        is_due_by_image_id[placement.image_id] = is_frame_due(animation, now)
          or is_flash_due(animation, now)
      end
      has_due = has_due or is_due_by_image_id[placement.image_id]
    end
  end
  if not has_running then
    stop_timer()
    return
  end
  if not has_due or is_screen_overdrawn() then return end
  local visible_keys = collect_visible_keys()
  ---@type ScreenImagePlacementProps[]
  local due_placements = {}
  ---@type table<integer, boolean>
  local is_shown_by_image_id = {}
  for _, placement in ipairs(playing_placements) do
    if
      is_due_by_image_id[placement.image_id]
      and visible_keys[placement_key(placement)]
    then
      due_placements[#due_placements + 1] = placement
      is_shown_by_image_id[placement.image_id] = true
    end
  end
  for image_id in pairs(is_shown_by_image_id) do
    local animation = animations_by_image_id[image_id]
    advance(animation, now)
    show_frame(image_id, animation, now)
  end
  if #due_placements > 0 then
    vim.api.nvim_ui_send(positioned_image_painter.build_output(due_placements))
  end
end

local function start_timer()
  if timer then return end
  timer = vim.uv.new_timer()
  if not timer then return end
  timer:start(TICK_MS, TICK_MS, vim.schedule_wrap(tick))
end

---@param image_id integer
---@param frames string[]
---@param delays_ms integer[]
---@param loop boolean
---@param is_complete boolean
---@param path? string
function animation_player.register(
  image_id,
  frames,
  delays_ms,
  loop,
  is_complete,
  path
)
  local prepared = animations_by_image_id[image_id]
  if #frames < 2 and is_complete then
    animation_player.stop(image_id)
    return
  end
  local image = graphics_image_registry.positioned(image_id)
  local delays = clamp_delays(delays_ms)
  local now = vim.uv.now()
  ---@type AnimationProps
  local animation = {
    frames = vim.list_slice(frames),
    delays_ms = delays,
    loop = loop,
    index = 1,
    due_ms = now + (delays[1] or 0),
    is_complete = is_complete,
    is_paused = prepared and prepared.is_paused
      or animation_player.was_paused(path) == true,
    path = path,
    strips = prepared and prepared.strips or image and image.strips,
    flash_start_ms = prepared and prepared.flash_start_ms,
    flash_due_ms = now,
  }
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
    frames = { image.payload },
    delays_ms = { MIN_FRAME_DELAY_MS },
    loop = false,
    index = 1,
    due_ms = 0,
    is_complete = false,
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
  if is_finished(animation) then
    animation.index = 1
    animation.due_ms = now + animation.delays_ms[1]
  else
    animation.due_ms = now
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
---@param frames string[]
---@param delays_ms integer[]
---@param is_complete boolean
function animation_player.append(image_id, frames, delays_ms, is_complete)
  local animation = animations_by_image_id[image_id]
  if not animation then return end
  vim.list_extend(animation.frames, frames)
  vim.list_extend(animation.delays_ms, clamp_delays(delays_ms))
  animation.is_complete = is_complete
end

---@param image_id integer
function animation_player.stop(image_id)
  local animation = animations_by_image_id[image_id]
  if not animation then return end
  animations_by_image_id[image_id] = nil
  local image = graphics_image_registry.positioned(image_id)
  if image then
    image.payload = animation.frames[1]
    image.strips = animation.strips
  end
  positioned_image_painter.request_repaint()
end

---@param image_id integer
function animation_player.forget(image_id)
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
  for _, placement in ipairs(screen_placements) do
    if not placement.strip and animations_by_image_id[placement.image_id] then
      playing_placements[#playing_placements + 1] = placement
    end
  end
  if #playing_placements > 0 then
    start_timer()
  else
    stop_timer()
  end
end

function animation_player.reset()
  stop_timer()
  playing_placements = {}
  animations_by_image_id = {}
  is_paused_by_path = {}
end

return animation_player
