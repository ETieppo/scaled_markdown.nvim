local config_store = require 'scaled_markdown.core.config.config_store'

---@class node_width
local node_width = {}

---@param text_area_width integer
---@param node MaxWidthProps
---@return integer
function node_width.resolve(text_area_width, node)
  local max_width = node.max_width or config_store.get().max_width
  if not max_width then return text_area_width end
  return math.min(text_area_width, max_width)
end

---@param available_width integer
---@param content_width integer
---@return integer
function node_width.center(available_width, content_width)
  return math.max(0, math.floor((available_width - content_width) / 2))
end

return node_width
