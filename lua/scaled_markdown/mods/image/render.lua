local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local node_children = require 'scaled_markdown.core.parser.node_children'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local inline_virtual_text =
  require 'scaled_markdown.core.render.inline_virtual_text'
local image_block = require 'scaled_markdown.core.image.image_block'
local image_link = require 'scaled_markdown.core.image.image_link'
local image_highlight = require 'scaled_markdown.mods.image.highlight'

local IMAGE_DESCRIPTION_NODE_TYPE = 'image_description'
local LINK_DESTINATION_NODE_TYPE = 'link_destination'

---@alias ImageContextProps RenderContextProps<ImageConfigProps>

---@class image_render
local image_render = {}

---@param capture_dto CaptureProps
---@param context_dto ImageContextProps
---@return boolean
local function draw_picture(capture_dto, context_dto)
  if capture_dto.start_row ~= capture_dto.end_row then return false end
  local destination_node =
    node_children.find_by_type(capture_dto.node, LINK_DESTINATION_NODE_TYPE)
  if not destination_node then return false end
  return image_block.render(context_dto, {
    row = capture_dto.start_row,
    start_col = capture_dto.start_col,
    end_col = capture_dto.end_col,
    wrapper = image_link.find_wrapper(capture_dto.node),
    src = vim.treesitter.get_node_text(destination_node, context_dto.buf),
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
