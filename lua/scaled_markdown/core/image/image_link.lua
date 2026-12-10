local node_children = require 'scaled_markdown.core.parser.node_children'

local LINK_TEXT_NODE_TYPE = 'link_text'
local LINK_DESTINATION_NODE_TYPE = 'link_destination'
local IMAGE_NODE_TYPE = 'image'
local INLINE_LANGUAGE = 'markdown_inline'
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
---@param source integer|string
---@return string?
function image_link.read_source(image_node, source)
  local destination_node =
    node_children.find_by_type(image_node, LINK_DESTINATION_NODE_TYPE)
  return destination_node
    and vim.treesitter.get_node_text(destination_node, source)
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
---@return string?
function image_link.read_standalone_source(text)
  if not text:find(IMAGE_MARKER, 1, true) then return nil end
  local tree =
    vim.treesitter.get_string_parser(text, INLINE_LANGUAGE):parse()[1]
  ---@type TSNode[]
  local images = {}
  collect_images(tree:root(), images)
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
