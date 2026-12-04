local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local node_children = require 'scaled_markdown.core.parser.node_children'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local inline_virtual_text =
  require 'scaled_markdown.core.render.inline_virtual_text'
local image_highlight = require 'scaled_markdown.mods.image.highlight'

local IMAGE_DESCRIPTION_NODE_TYPE = 'image_description'

---@alias ImageContextProps RenderContextProps<ImageConfigProps>

---@class image_render
local image_render = {}

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function image_render.render(capture_dto, mod_context_dto)
  ---@type ImageContextProps
  local context_dto = mod_context_dto
  local description_node =
    node_children.find_by_type(capture_dto.node, IMAGE_DESCRIPTION_NODE_TYPE)
  if not description_node then return end
  local writer = context_dto.writer
  local description_start_row, description_start_col, description_end_row, description_end_col =
    description_node:range()
  inline_virtual_text.add(
    writer,
    capture_dto.start_row,
    capture_dto.start_col,
    context_dto.mod_config.icon,
    highlight_override.group(
      image_highlight.GROUPS.ICON,
      context_dto.mod_config
    )
  )
  concealed_range.hide(
    writer,
    capture_dto.start_row,
    capture_dto.start_col,
    description_start_row,
    description_start_col
  )
  highlighted_range.apply(
    writer,
    description_start_row,
    description_start_col,
    description_end_row,
    description_end_col,
    highlight_override.group(
      image_highlight.GROUPS.DESCRIPTION,
      context_dto.mod_config
    )
  )
  concealed_range.hide(
    writer,
    description_end_row,
    description_end_col,
    capture_dto.end_row,
    capture_dto.end_col
  )
end

return image_render
