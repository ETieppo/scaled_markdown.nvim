local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'

---@class heading_renderer_style
local renderer_style = {}

---@param head_props HeadProps
---@param renderer? RendererEnum
---@return HeadProps
function renderer_style.of(head_props, renderer)
  ---@type table<RendererEnum, HeadProps>
  local renderer_props = head_props
  return renderer and renderer_props[renderer] or head_props
end

---@param head_props HeadProps
---@return HeadProps
function renderer_style.plain(head_props)
  return renderer_style.of(head_props, RENDERER_ENUM.PLAIN)
end

---@param head_props HeadProps
---@return string?
function renderer_style.icon(head_props)
  if head_props.icon == '' then return nil end
  return head_props.icon
end

---@param head_props HeadProps
---@return boolean
function renderer_style.is_enabled(head_props)
  return head_props.enabled ~= false
end

return renderer_style
