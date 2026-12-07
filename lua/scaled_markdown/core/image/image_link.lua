local image_prefix = require 'scaled_markdown.core.image.image_prefix'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_source = require 'scaled_markdown.core.image.image_source'
local node_children = require 'scaled_markdown.core.parser.node_children'

local IMAGE_NODE_TYPE = 'image'
local LINK_TEXT_NODE_TYPE = 'link_text'
local LINK_DESTINATION_NODE_TYPE = 'link_destination'

---@class image_link
local image_link = {}

---@param text_node TSNode
---@param image_node TSNode
---@return boolean
local function is_only_content(text_node, image_node)
  local text_row, text_col, text_end_row, text_end_col = text_node:range()
  local row, col, end_row, end_col = image_node:range()
  return text_row == row
    and text_col == col
    and text_end_row == end_row
    and text_end_col == end_col
end

---@param image_node TSNode
---@return ImageWrapperProps?
function image_link.find_wrapper(image_node)
  local text_node = image_node:parent()
  local link_node = text_node and text_node:parent()
  if
    not text_node
    or not link_node
    or text_node:type() ~= LINK_TEXT_NODE_TYPE
    or not is_only_content(text_node, image_node)
  then
    return nil
  end
  local start_row, start_col, end_row, end_col = link_node:range()
  if start_row ~= end_row then return nil end
  return { start_col = start_col, end_col = end_col }
end

---@param image_node TSNode
---@param buf integer
---@return string?
function image_link.read_source(image_node, buf)
  local destination_node =
    node_children.find_by_type(image_node, LINK_DESTINATION_NODE_TYPE)
  return destination_node
    and vim.treesitter.get_node_text(destination_node, buf)
end

---@param context_dto RenderContextProps<ModConfigProps>
---@param text_node TSNode
---@return boolean
function image_link.holds_picture(context_dto, text_node)
  local image_node = node_children.find_by_type(text_node, IMAGE_NODE_TYPE)
  local wrapper = image_node and image_link.find_wrapper(image_node)
  if not image_node or not wrapper then return false end
  if not image_service.is_available() then return false end
  local line = context_dto.line_at((image_node:range()))
  if not image_prefix.stands_alone(line, wrapper) then return false end
  local src = image_link.read_source(image_node, context_dto.buf)
  return src ~= nil and image_source.resolve(context_dto.buf, src) ~= nil
end

return image_link
