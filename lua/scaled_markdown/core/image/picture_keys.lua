local animation_player = require 'scaled_markdown.core.image.animation_player'
local buffer_keymap = require 'scaled_markdown.core.buffer.buffer_keymap'
local config_store = require 'scaled_markdown.core.config.config_store'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local link_opener = require 'scaled_markdown.core.link.link_opener'
local picture_fullscreen =
  require 'scaled_markdown.core.image.picture_fullscreen'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local window_cursor = require 'scaled_markdown.core.window.window_cursor'

local PLAY_DESCRIPTION = 'Play or pause the picture'
local OPEN_DESCRIPTION = 'Open the picture with the system viewer'
local FULLSCREEN_DESCRIPTION = 'Show the picture full screen'
local PAN_LEFT_DESCRIPTION = 'Show more of the picture on its left'
local PAN_RIGHT_DESCRIPTION = 'Show more of the picture on its right'
local ZOOM_IN_DESCRIPTION = 'Show the picture larger'
local ZOOM_OUT_DESCRIPTION = 'Show the picture smaller'

---@class PictureKeyAbilitiesProps
---@field can_play boolean
---@field can_pan boolean
---@field can_zoom boolean

---@class PictureKeysStateProps
---@field can_play boolean
---@field can_pan boolean
---@field can_zoom boolean
---@field image_id? integer
---@field keymap BufferKeymapProps

---@class picture_keys
local picture_keys = {}

---@type table<integer, PictureKeysStateProps>
local states_by_buffer = {}

---@param placement ImagePlacementProps
---@return boolean
local function can_play(placement)
  return placement.picture ~= nil
    and placement.picture.motion ~= nil
    and animation_player.is_animated(placement.image_id)
end

---@param buf integer
---@param placement ImagePlacementProps
---@return boolean
local function can_pan(buf, placement)
  return placement.picture ~= nil
    and picture_pan.can_pan(buf, placement.picture.source.path)
end

---@param buf integer
---@param placement ImagePlacementProps
---@return boolean
local function can_zoom(buf, placement)
  return placement.picture ~= nil
    and picture_zoom.can_zoom(buf, placement.picture.source.path)
end

---@param buf integer
---@return ImagePlacementProps?
local function find_picture(buf)
  local row, col = window_cursor.position(0)
  ---@type ImagePlacementProps?
  local first = nil
  for _, placement in ipairs(image_placement_registry.list_written_on(buf, row)) do
    if placement.picture then
      local source = placement.source
      if source and col >= source.start_col and col < source.end_col then
        return placement
      end
      if not first or (can_play(placement) and not can_play(first)) then
        first = placement
      end
    end
  end
  return first
end

---@param buf integer
---@param keymap BufferKeymapProps
---@param key string|false|nil
---@param description string
---@param action fun(placement: ImagePlacementProps)
local function map(buf, keymap, key, description, action)
  if not key then return end
  buffer_keymap.map(keymap, key, description, function()
    local placement = find_picture(buf)
    if placement then action(placement) end
  end, { nowait = true })
end

---@param buf integer
---@param keymap BufferKeymapProps
---@param key string|false|nil
---@param description string
---@param step fun(buf: integer, path: string, steps: integer)
---@param direction integer
local function map_step(buf, keymap, key, description, step, direction)
  map(buf, keymap, key, description, function(placement)
    step(
      buf,
      (placement.picture --[[@as PlacedPictureProps]]).source.path,
      direction * vim.v.count1
    )
  end)
end

---@param buf integer
---@param abilities PictureKeyAbilitiesProps
---@return PictureKeysStateProps
local function map_all(buf, abilities)
  local is_playable, is_pannable = abilities.can_play, abilities.can_pan
  local keymap = buffer_keymap.new(buf)
  local images = config_store.get().images --[[@as ImagesProps]]
  local keys = images.keys --[[@as ImageKeysProps]]
  if is_playable then
    map(
      buf,
      keymap,
      keys.play,
      PLAY_DESCRIPTION,
      function(placement) animation_player.toggle(placement.image_id) end
    )
  else
    map(buf, keymap, keys.open, OPEN_DESCRIPTION, function(placement)
      link_opener.open_externally(
        (placement.picture --[[@as PlacedPictureProps]]).source.path
      )
    end)
  end
  map(buf, keymap, keys.fullscreen, FULLSCREEN_DESCRIPTION, function(placement)
    picture_fullscreen.open(placement.picture --[[@as PlacedPictureProps]])
  end)
  if is_pannable then
    map_step(
      buf,
      keymap,
      keys.pan_left,
      PAN_LEFT_DESCRIPTION,
      picture_pan.step,
      -1
    )
    map_step(
      buf,
      keymap,
      keys.pan_right,
      PAN_RIGHT_DESCRIPTION,
      picture_pan.step,
      1
    )
  end
  if abilities.can_zoom then
    map_step(
      buf,
      keymap,
      keys.zoom_in,
      ZOOM_IN_DESCRIPTION,
      picture_zoom.step,
      1
    )
    map_step(
      buf,
      keymap,
      keys.zoom_out,
      ZOOM_OUT_DESCRIPTION,
      picture_zoom.step,
      -1
    )
  end
  return {
    can_play = is_playable,
    can_pan = is_pannable,
    can_zoom = abilities.can_zoom,
    keymap = keymap,
  }
end

---@param buf integer
---@return boolean
function picture_keys.has_picture(buf) return find_picture(buf) ~= nil end

---@param buf integer
function picture_keys.release(buf)
  local state = states_by_buffer[buf]
  states_by_buffer[buf] = nil
  if state then buffer_keymap.release(state.keymap) end
end

---@param buf integer
function picture_keys.update(buf)
  if vim.api.nvim_get_current_buf() ~= buf then return end
  local placement = find_picture(buf)
  if not placement then
    picture_keys.release(buf)
    return
  end
  ---@type PictureKeyAbilitiesProps
  local abilities = {
    can_play = can_play(placement),
    can_pan = can_pan(buf, placement),
    can_zoom = can_zoom(buf, placement),
  }
  local state = states_by_buffer[buf]
  if
    not state
    or state.can_play ~= abilities.can_play
    or state.can_pan ~= abilities.can_pan
    or state.can_zoom ~= abilities.can_zoom
  then
    picture_keys.release(buf)
    state = map_all(buf, abilities)
    states_by_buffer[buf] = state
  end
  if state.image_id == placement.image_id then return end
  state.image_id = placement.image_id
  animation_player.flash(placement.image_id)
end

return picture_keys
