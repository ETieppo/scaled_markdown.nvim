local buffer_keymap = require 'scaled_markdown.core.buffer.buffer_keymap'
local config_store = require 'scaled_markdown.core.config.config_store'
local link_at_cursor = require 'scaled_markdown.core.link.link_at_cursor'
local link_opener = require 'scaled_markdown.core.link.link_opener'
local window_cursor = require 'scaled_markdown.core.window.window_cursor'

local FOLLOW_DESCRIPTION = 'Follow the link under the cursor'

---@class link_keys
local link_keys = {}

---@type table<integer, BufferKeymapProps>
local keymaps_by_buffer = {}

---@param buf integer
---@return LinkAtCursorProps?
function link_keys.find(buf)
  local row, col = window_cursor.position(0)
  return link_at_cursor.find(buf, row, col)
end

---@param buf integer
function link_keys.release(buf)
  local keymap = keymaps_by_buffer[buf]
  keymaps_by_buffer[buf] = nil
  if keymap then buffer_keymap.release(keymap) end
end

---@param buf integer
function link_keys.map(buf)
  if keymaps_by_buffer[buf] then return end
  local links = config_store.get().links --[[@as LinksProps]]
  local key = (links.keys --[[@as LinkKeysProps]]).follow
  if not key then return end
  local keymap = buffer_keymap.new(buf)
  buffer_keymap.map(keymap, key, FOLLOW_DESCRIPTION, function()
    local link = link_keys.find(buf)
    if link then link_opener.follow(buf, link.destination) end
  end, { nowait = true })
  keymaps_by_buffer[buf] = keymap
end

return link_keys
