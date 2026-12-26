local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local mpv_client = require 'scaled_markdown.core.image.mpv_client'

local MAX_STEP_MS = 100
local STALL_MS = 3000
local IDLE_MS = 10000
local END_FORMAT = '%.3f'
local AUGROUP_NAME = 'ScaledMarkdownPlaybackSound'
local READY_EVENT = 'playback-restart'
local OBSERVER_ID = 1
local END_PROPERTY = 'eof-reached'
local POSITION_PROPERTY = 'time-pos'
local PAUSE_PROPERTY = 'pause'

---@class PlaybackSoundProps
---@field request fun()
---@field is_requested fun(): boolean
---@field hear fun(start_ms: number, now: number): number?
---@field hold fun()
---@field rewind fun()
---@field finish fun(end_ms: number)
---@field release fun()

---@class playback_sound
local playback_sound = {}

---@type table<PlaybackSoundProps, true>
local open_sounds = {}
local is_watching_suspend = false

local function watch_suspend()
  if is_watching_suspend then return end
  is_watching_suspend = true
  vim.api.nvim_create_autocmd('VimSuspend', {
    group = vim.api.nvim_create_augroup(AUGROUP_NAME, { clear = true }),
    callback = function()
      for sound in pairs(open_sounds) do
        sound.hold()
      end
    end,
  })
end

---@param source SoundSourceProps
---@return PlaybackSoundProps
function playback_sound.new(source)
  ---@type PlaybackSoundProps
  local sound
  ---@type MpvClientProps?
  local client = nil
  local is_requested = false
  local is_silent = false
  local is_held = false
  local is_ready = false
  local is_over = false
  local is_asked = false
  local position_ms = 0
  local ahead_ms = 0
  local stalled_ms = 0
  local heard_ms = 0
  local hold_count = 0

  ---@param start_ms number
  local function wait_from(start_ms)
    is_ready = false
    is_over = false
    position_ms = start_ms
    ahead_ms = 0
    stalled_ms = 0
  end

  ---@param answered_ms number
  local function receive_position(answered_ms)
    is_asked = false
    if not is_ready then return end
    if answered_ms > position_ms then stalled_ms = 0 end
    position_ms = answered_ms
    ahead_ms = 0
  end

  ---@param message MpvMessageProps
  local function on_message(message)
    if message.event == READY_EVENT then
      is_ready = true
      stalled_ms = 0
    elseif message.name == END_PROPERTY then
      is_over = message.data == true
    elseif message.request_id and not message.event then
      if type(message.data) == 'number' then
        receive_position(message.data * CORE_CONSTANTS.MILLISECONDS_PER_SECOND)
      elseif message.error ~= 'success' then
        is_asked = false
      end
    end
  end

  local function on_exit()
    client = nil
    is_silent = true
    open_sounds[sound] = nil
  end

  ---@param start_ms number
  ---@param now number
  local function open(start_ms, now)
    client = mpv_client.open(source, start_ms, on_message, on_exit)
    if not client then
      is_silent = true
      return
    end
    wait_from(start_ms)
    is_held = false
    is_asked = false
    heard_ms = now
    open_sounds[sound] = true
    watch_suspend()
    client.send('observe_property', OBSERVER_ID, END_PROPERTY)
  end

  ---@param now number
  local function resume(now)
    if not is_held or not client then return end
    is_held = false
    ahead_ms = 0
    heard_ms = now
    client.send('set_property', PAUSE_PROPERTY, false)
  end

  sound = {
    request = function()
      is_requested = true
      is_silent = false
    end,

    is_requested = function() return is_requested end,

    hear = function(start_ms, now)
      if is_silent then return nil end
      if not client then open(start_ms, now) end
      resume(now)
      if not client or is_over then return nil end
      local step_ms = math.min(MAX_STEP_MS, now - heard_ms)
      heard_ms = now
      stalled_ms = stalled_ms + step_ms
      if stalled_ms > STALL_MS then
        is_silent = true
        sound.release()
        return nil
      end
      if not is_ready then return position_ms end
      if not is_asked then
        is_asked = true
        client.send('get_property', POSITION_PROPERTY)
      end
      ahead_ms = math.min(MAX_STEP_MS, ahead_ms + step_ms)
      return position_ms + ahead_ms
    end,

    hold = function()
      if is_held or not client then return end
      is_held = true
      client.send('set_property', PAUSE_PROPERTY, true)
      hold_count = hold_count + 1
      local held_count = hold_count
      vim.defer_fn(function()
        if is_held and hold_count == held_count then sound.release() end
      end, IDLE_MS)
    end,

    rewind = function()
      if not client then return end
      wait_from(0)
      client.send('seek', 0, 'absolute+exact')
    end,

    finish = function(end_ms)
      is_requested = false
      if not client then return end
      if is_over then
        sound.release()
        return
      end
      client.send('set_property', 'keep-open', 'no')
      client.send(
        'set_property',
        'end',
        END_FORMAT:format(end_ms / CORE_CONSTANTS.MILLISECONDS_PER_SECOND)
      )
    end,

    release = function()
      open_sounds[sound] = nil
      if client then client.close() end
      client = nil
    end,
  }
  return sound
end

return playback_sound
