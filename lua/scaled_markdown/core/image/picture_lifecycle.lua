local cursor_keys = require 'scaled_markdown.core.buffer.cursor_keys'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local inline_picture_wrap =
  require 'scaled_markdown.core.image.inline_picture_wrap'
local pannable_block = require 'scaled_markdown.core.window.pannable_block'
local picture_block_cursor =
  require 'scaled_markdown.core.window.picture_block_cursor'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local picture_line_conceal =
  require 'scaled_markdown.core.window.picture_line_conceal'
local picture_zoom = require 'scaled_markdown.core.image.picture_zoom'
local picture_scroll = require 'scaled_markdown.core.image.picture_scroll'
local render_diagnostics =
  require 'scaled_markdown.core.render.render_diagnostics'

---@class picture_lifecycle
local picture_lifecycle = {}

---@param buf integer
function picture_lifecycle.begin_render(buf)
  image_demand.clear(buf)
  image_file_watcher.clear(buf)
  pannable_block.clear(buf)
  render_diagnostics.begin_render(buf)
end

---@param buf integer
---@param batch ExtmarkBatchProps
function picture_lifecycle.commit(buf, batch)
  local view = picture_scroll.save_view(buf)
  batch.commit()
  picture_scroll.keep_view(buf, view)
  image_file_watcher.sync()
  picture_line_conceal.update(buf)
  cursor_keys.update(buf)
  picture_scroll.update(buf)
  render_diagnostics.commit(buf)
end

---@param buf integer
function picture_lifecycle.clear(buf)
  picture_lifecycle.begin_render(buf)
  image_file_watcher.sync()
  render_diagnostics.clear(buf)
end

---@param buf integer
function picture_lifecycle.on_cursor_moved(buf)
  picture_block_cursor.on_cursor_moved(buf)
  picture_line_conceal.update(buf)
  cursor_keys.update(buf)
  picture_scroll.on_cursor_moved(buf)
end

---@param win integer
function picture_lifecycle.on_buffer_left(win)
  picture_scroll.restore_scrolloff(win)
end

---@param buf integer
function picture_lifecycle.release(buf)
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    picture_line_conceal.release(win)
    picture_block_cursor.release(win)
  end
  cursor_keys.release(buf)
  inline_picture_wrap.release(buf)
  picture_pan.release(buf)
  pannable_block.clear(buf)
  picture_zoom.release(buf)
  picture_scroll.release(buf)
end

return picture_lifecycle
