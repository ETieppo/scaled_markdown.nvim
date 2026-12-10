local animation_player = require 'scaled_markdown.core.image.animation_player'
local config_store = require 'scaled_markdown.core.config.config_store'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local picture_fullscreen =
  require 'scaled_markdown.core.image.picture_fullscreen'

local NORMAL_MODE = 'n'
local PLAY_DESCRIPTION = 'Play or pause the picture'
local FULLSCREEN_DESCRIPTION = 'Show the picture full screen'

---@class PictureKeysStateProps
---@field can_play boolean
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
---@param is_playable boolean
---@return PictureKeysStateProps
local function map_all(buf, is_playable)
  ---@type PictureKeysStateProps
  local state = { can_play = is_playable, keys = {}, replaced_mappings = {} }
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
  local is_playable = can_play(placement)
  local state = states_by_buffer[buf]
  if not state or state.can_play ~= is_playable then
    picture_keys.release(buf)
    state = map_all(buf, is_playable)
    states_by_buffer[buf] = state
  end
  if state.image_id == placement.image_id then return end
  state.image_id = placement.image_id
  animation_player.flash(placement.image_id)
end

return picture_keys
