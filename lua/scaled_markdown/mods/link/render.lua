local decorated_label = require 'scaled_markdown.core.render.decorated_label'
local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local link_highlight = require 'scaled_markdown.mods.link.highlight'
local link_label = require 'scaled_markdown.mods.link.link_label'

---@alias LinkContextDto RenderContextDto<LinkConfigProps>

---@class link_render
local link_render = {}

---@param capture_dto CaptureDto
---@param mod_context_dto RenderContextDto<ModConfigProps>
function link_render.render(capture_dto, mod_context_dto)
  ---@type LinkContextDto
  local context_dto = mod_context_dto
  local label =
    link_label.find(capture_dto.name, capture_dto.node, context_dto.mod_config)
  if not label then return end
  decorated_label.render(
    context_dto.writer,
    capture_dto,
    label.range,
    label.kind_props.icon,
    highlight_override.group(link_highlight.GROUPS.ICON, label.kind_props),
    highlight_override.group(link_highlight.GROUPS.TEXT, label.kind_props)
  )
end

return link_render
