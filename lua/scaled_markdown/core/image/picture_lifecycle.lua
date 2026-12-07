local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local picture_keys = require 'scaled_markdown.core.image.picture_keys'
local picture_line_conceal =
  require 'scaled_markdown.core.window.picture_line_conceal'
local picture_scroll = require 'scaled_markdown.core.image.picture_scroll'

---@class picture_lifecycle
local picture_lifecycle = {}

---@param buf integer
function picture_lifecycle.begin_render(buf)
  image_demand.clear(buf)
  image_file_watcher.clear(buf)
end

---@param buf integer
---@param batch ExtmarkBatchProps
function picture_lifecycle.commit(buf, batch)
  local view = picture_scroll.save_view(buf)
  batch.commit()
  picture_scroll.keep_view(buf, view)
  image_file_watcher.sync()
  picture_line_conceal.update(buf)
  picture_keys.update(buf)
  picture_scroll.update(buf)
end

---@param buf integer
function picture_lifecycle.clear(buf)
  picture_lifecycle.begin_render(buf)
  image_file_watcher.sync()
end

---@param buf integer
function picture_lifecycle.on_cursor_moved(buf)
  picture_line_conceal.update(buf)
  picture_keys.update(buf)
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
  end
  picture_keys.release(buf)
  picture_scroll.release(buf)
end

return picture_lifecycle
