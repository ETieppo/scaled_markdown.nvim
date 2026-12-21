local buffer_keymap = require 'scaled_markdown.core.buffer.buffer_keymap'
local config_store = require 'scaled_markdown.core.config.config_store'
local pannable_block = require 'scaled_markdown.core.window.pannable_block'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local window_cursor = require 'scaled_markdown.core.window.window_cursor'

local PAN_LEFT_DESCRIPTION = 'Show more of the block on its left'
local PAN_RIGHT_DESCRIPTION = 'Show more of the block on its right'

---@class PannableBlockKeysStateProps
---@field key string
---@field keymap BufferKeymapProps

---@class pannable_block_keys
local pannable_block_keys = {}

---@type table<integer, PannableBlockKeysStateProps>
local states_by_buffer = {}

---@param buf integer
---@return PannableBlockProps?
local function find_block(buf)
  local block = pannable_block.find(buf, window_cursor.row(0))
  if block and picture_pan.can_pan(buf, block.key) then return block end
  return nil
end

---@param keymap BufferKeymapProps
---@param key string|false|nil
---@param description string
---@param block_key string
---@param direction integer
local function map_step(keymap, key, description, block_key, direction)
  if not key then return end
  buffer_keymap.map(
    keymap,
    key,
    description,
    function() picture_pan.step(keymap.buf, block_key, direction * vim.v.count1) end,
    { nowait = true }
  )
end

---@param buf integer
---@param block_key string
---@return PannableBlockKeysStateProps
local function map_all(buf, block_key)
  local keymap = buffer_keymap.new(buf)
  local images = config_store.get().images --[[@as ImagesProps]]
  local keys = images.keys --[[@as ImageKeysProps]]
  map_step(keymap, keys.pan_left, PAN_LEFT_DESCRIPTION, block_key, -1)
  map_step(keymap, keys.pan_right, PAN_RIGHT_DESCRIPTION, block_key, 1)
  return { key = block_key, keymap = keymap }
end

---@param buf integer
function pannable_block_keys.release(buf)
  local state = states_by_buffer[buf]
  states_by_buffer[buf] = nil
  if state then buffer_keymap.release(state.keymap) end
end

---@param buf integer
function pannable_block_keys.update(buf)
  if vim.api.nvim_get_current_buf() ~= buf then return end
  local block = find_block(buf)
  local state = states_by_buffer[buf]
  if state and block and state.key == block.key then return end
  pannable_block_keys.release(buf)
  if block then states_by_buffer[buf] = map_all(buf, block.key) end
end

return pannable_block_keys
