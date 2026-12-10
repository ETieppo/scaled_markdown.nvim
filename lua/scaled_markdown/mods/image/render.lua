local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local decorated_label = require 'scaled_markdown.core.render.decorated_label'
local node_children = require 'scaled_markdown.core.parser.node_children'
local node_range = require 'scaled_markdown.core.parser.node_range'
local image_block = require 'scaled_markdown.core.image.image_block'
local image_link = require 'scaled_markdown.core.image.image_link'
local image_highlight = require 'scaled_markdown.mods.image.highlight'

local IMAGE_DESCRIPTION_NODE_TYPE = 'image_description'

---@alias ImageContextProps RenderContextProps<ImageConfigProps>

---@class image_render
local image_render = {}

---@param capture_dto CaptureProps
---@param context_dto ImageContextProps
---@return boolean
local function draw_picture(capture_dto, context_dto)
  if capture_dto.start_row ~= capture_dto.end_row then return false end
  local src = image_link.read_source(capture_dto.node, context_dto.buf)
  if not src then return false end
  return image_block.render(context_dto, {
    row = capture_dto.start_row,
    start_col = capture_dto.start_col,
    end_col = capture_dto.end_col,
    wrapper = image_link.find_wrapper(capture_dto.node),
    src = src,
  })
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function image_render.render(capture_dto, mod_context_dto)
  ---@type ImageContextProps
  local context_dto = mod_context_dto
  if draw_picture(capture_dto, context_dto) then return end
  local description_node =
    node_children.find_by_type(capture_dto.node, IMAGE_DESCRIPTION_NODE_TYPE)
  if not description_node then return end
  decorated_label.render(
    context_dto.writer,
    capture_dto,
    node_range.of(description_node),
    context_dto.mod_config.icon,
    highlight_override.group(
      image_highlight.GROUPS.ICON,
      context_dto.mod_config
    ),
    highlight_override.group(
      image_highlight.GROUPS.DESCRIPTION,
      context_dto.mod_config
    )
  )
end

return image_render
