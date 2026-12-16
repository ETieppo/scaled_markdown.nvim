local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local node_children = require 'scaled_markdown.core.parser.node_children'

local LINK_TEXT_NODE_TYPE = 'link_text'
local LINK_DESTINATION_NODE_TYPE = 'link_destination'
local DESCRIPTION_NODE_TYPE = 'image_description'
local IMAGE_NODE_TYPE = 'image'
local IMAGE_MARKER = '!['
local LAST_VISIBLE_PATTERN = '^.*%S'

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
---@return TSNode?
function image_link.find_description(image_node)
  return node_children.find_by_type(image_node, DESCRIPTION_NODE_TYPE)
end

---@param image_node TSNode
---@param source integer|string
---@return string?
function image_link.read_source(image_node, source)
  return node_children.read_text_by_type(
    image_node,
    LINK_DESTINATION_NODE_TYPE,
    source
  )
end

---@param node TSNode
---@param images TSNode[]
local function collect_images(node, images)
  if node:type() == IMAGE_NODE_TYPE then
    images[#images + 1] = node
    return
  end
  for child in node:iter_children() do
    collect_images(child, images)
  end
end

---@param text string
---@return TSNode[]
function image_link.find_all(text)
  ---@type TSNode[]
  local images = {}
  if text:find(IMAGE_MARKER, 1, true) then
    collect_images(markdown_tree.inline_root(text), images)
  end
  return images
end

---@param text string
---@return string?
function image_link.read_standalone_source(text)
  local images = image_link.find_all(text)
  if #images ~= 1 then return nil end
  local _, start_col, _, end_col = images[1]:range()
  local wrapper = image_link.find_wrapper(images[1])
  if wrapper then
    start_col, end_col = wrapper.start_col, wrapper.end_col
  end
  local first_visible_col = text:find '%S' - 1
  local visible_end_col = #text:match(LAST_VISIBLE_PATTERN)
  if start_col ~= first_visible_col or end_col ~= visible_end_col then
    return nil
  end
  return image_link.read_source(images[1], text)
end

return image_link
