local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local link_reference_index =
  require 'scaled_markdown.core.link.link_reference_index'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local node_children = require 'scaled_markdown.core.parser.node_children'

local DESTINATION_NODE_TYPE = 'link_destination'
local LABEL_NODE_TYPE = 'link_label'
local TEXT_NODE_TYPE = 'link_text'
local INLINE_LINK_NODE_TYPE = 'inline_link'
local IMAGE_NODE_TYPE = 'image'
local FULL_REFERENCE_LINK_NODE_TYPE = 'full_reference_link'
local COLLAPSED_REFERENCE_LINK_NODE_TYPE = 'collapsed_reference_link'
local SHORTCUT_LINK_NODE_TYPE = 'shortcut_link'
local URI_AUTOLINK_NODE_TYPE = 'uri_autolink'
local EMAIL_AUTOLINK_NODE_TYPE = 'email_autolink'
local EMAIL_SCHEME = 'mailto:'
local ANGLE_BRACKETS_PATTERN = '^<(.*)>$'
local AUTOLINK_DELIMITER_WIDTH = CORE_CONSTANTS.AUTOLINK_DELIMITER_WIDTH

---@class LinkAtCursorProps
---@field destination string
---@field is_image boolean

---@class link_at_cursor
local link_at_cursor = {}

---@param node TSNode
---@param buf integer
---@return string?
local function read_destination(node, buf)
  local text = node_children.read_text_by_type(node, DESTINATION_NODE_TYPE, buf)
  return text and (text:match(ANGLE_BRACKETS_PATTERN) or text)
end

---@param node TSNode
---@param buf integer
---@param child_type string
---@return string?
local function read_reference(node, buf, child_type)
  local label = node_children.read_text_by_type(node, child_type, buf)
  return label and link_reference_index.find(buf, label)
end

---@param node TSNode
---@param buf integer
---@return string
local function read_autolink(node, buf)
  local text = vim.treesitter.get_node_text(node, buf)
  return text:sub(
    AUTOLINK_DELIMITER_WIDTH + 1,
    #text - AUTOLINK_DELIMITER_WIDTH
  )
end

---@param node TSNode
---@param buf integer
---@return string?
local function read_link_destination(node, buf)
  local node_type = node:type()
  if node_type == INLINE_LINK_NODE_TYPE or node_type == IMAGE_NODE_TYPE then
    return read_destination(node, buf)
  elseif node_type == FULL_REFERENCE_LINK_NODE_TYPE then
    return read_reference(node, buf, LABEL_NODE_TYPE)
  elseif
    node_type == COLLAPSED_REFERENCE_LINK_NODE_TYPE
    or node_type == SHORTCUT_LINK_NODE_TYPE
  then
    return read_reference(node, buf, TEXT_NODE_TYPE)
  elseif node_type == URI_AUTOLINK_NODE_TYPE then
    return read_autolink(node, buf)
  elseif node_type == EMAIL_AUTOLINK_NODE_TYPE then
    return EMAIL_SCHEME .. read_autolink(node, buf)
  end
  return nil
end

---@param buf integer
---@param row integer
---@param col integer
---@return LinkAtCursorProps?
function link_at_cursor.find(buf, row, col)
  local parser = markdown_tree.parser(buf)
  if not parser then return nil end
  parser:parse { row, row + 1 }
  local node = vim.treesitter.get_node {
    bufnr = buf,
    pos = { row, col },
    ignore_injections = false,
  }
  ---@type LinkAtCursorProps?
  local found = nil
  while node do
    local destination = read_link_destination(node, buf)
    if destination then
      found = {
        destination = destination,
        is_image = node:type() == IMAGE_NODE_TYPE,
      }
    end
    node = node:parent()
  end
  return found
end

return link_at_cursor
