local animation_player = require 'scaled_markdown.core.image.animation_player'
local config_store = require 'scaled_markdown.core.config.config_store'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local picture_fullscreen =
  require 'scaled_markdown.core.image.picture_fullscreen'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'

local NORMAL_MODE = 'n'
local PLAY_DESCRIPTION = 'Play or pause the picture'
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
---@field keys string[]
---@field replaced_mappings table<string, any>[]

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
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1] - 1, cursor[2]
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
---@param state PictureKeysStateProps
---@param key string|false|nil
---@param description string
---@param action fun(placement: ImagePlacementProps)
local function map(buf, state, key, description, action)
  if not key then return end
  local replaced = vim.api.nvim_buf_call(
    buf,
    function() return vim.fn.maparg(key, NORMAL_MODE, false, true) end
  )
  if replaced.buffer == 1 then
    table.insert(state.replaced_mappings, replaced)
  end
  table.insert(state.keys, key)
  vim.keymap.set(NORMAL_MODE, key, function()
    local placement = find_picture(buf)
    if placement then action(placement) end
  end, { buffer = buf, nowait = true, desc = description })
end

---@param buf integer
---@param state PictureKeysStateProps
---@param key string|false|nil
---@param description string
---@param step fun(buf: integer, path: string, steps: integer)
---@param direction integer
local function map_step(buf, state, key, description, step, direction)
  map(buf, state, key, description, function(placement)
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
  ---@type PictureKeysStateProps
  local state = {
    can_play = is_playable,
    can_pan = is_pannable,
    can_zoom = abilities.can_zoom,
    keys = {},
    replaced_mappings = {},
  }
  local images = config_store.get().images --[[@as ImagesProps]]
  local keys = images.keys --[[@as ImageKeysProps]]
  if is_playable then
    map(
      buf,
      state,
      keys.play,
      PLAY_DESCRIPTION,
      function(placement) animation_player.toggle(placement.image_id) end
    )
  end
  map(buf, state, keys.fullscreen, FULLSCREEN_DESCRIPTION, function(placement)
    picture_fullscreen.open(placement.picture --[[@as PlacedPictureProps]])
  end)
  if is_pannable then
    map_step(
      buf,
      state,
      keys.pan_left,
      PAN_LEFT_DESCRIPTION,
      picture_pan.step,
      -1
    )
    map_step(
      buf,
      state,
      keys.pan_right,
      PAN_RIGHT_DESCRIPTION,
      picture_pan.step,
      1
    )
  end
  if abilities.can_zoom then
    map_step(
      buf,
      state,
      keys.zoom_in,
      ZOOM_IN_DESCRIPTION,
      picture_zoom.step,
      1
    )
    map_step(
      buf,
      state,
      keys.zoom_out,
      ZOOM_OUT_DESCRIPTION,
      picture_zoom.step,
      -1
    )
  end
  return state
end

---@param buf integer
function picture_keys.release(buf)
  local state = states_by_buffer[buf]
  states_by_buffer[buf] = nil
  if not state or not vim.api.nvim_buf_is_valid(buf) then return end
  for _, key in ipairs(state.keys) do
    pcall(vim.keymap.del, NORMAL_MODE, key, { buffer = buf })
  end
  vim.api.nvim_buf_call(buf, function()
    for _, mapping in ipairs(state.replaced_mappings) do
      vim.fn.mapset(NORMAL_MODE, false, mapping)
    end
  end)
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
