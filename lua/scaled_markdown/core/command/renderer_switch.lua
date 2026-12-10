local art_cache = require 'scaled_markdown.core.render.art_cache'
local buffer_attachment =
  require 'scaled_markdown.core.buffer.buffer_attachment'
local config_store = require 'scaled_markdown.core.config.config_store'

---@class renderer_switch
local renderer_switch = {}

---@param renderer RendererEnum
function renderer_switch.apply(renderer)
  config_store.set_renderer(renderer)
  art_cache.clear()
  buffer_attachment.refresh_all()
end

return renderer_switch
