local link_keys = require 'scaled_markdown.core.link.link_keys'
local pannable_block_keys =
  require 'scaled_markdown.core.buffer.pannable_block_keys'
local picture_keys = require 'scaled_markdown.core.image.picture_keys'

---@class cursor_keys
local cursor_keys = {}

---@param buf integer
function cursor_keys.update(buf)
  if vim.api.nvim_get_current_buf() ~= buf then return end
  link_keys.release(buf)
  picture_keys.update(buf)
  pannable_block_keys.update(buf)
  local link = link_keys.find(buf)
  if not link then return end
  if link.is_image and picture_keys.has_picture(buf) then return end
  link_keys.map(buf)
end

---@param buf integer
function cursor_keys.release(buf)
  link_keys.release(buf)
  picture_keys.release(buf)
  pannable_block_keys.release(buf)
end

return cursor_keys
