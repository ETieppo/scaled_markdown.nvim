local link_reference_index =
  require 'scaled_markdown.core.link.link_reference_index'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'
local node_children = require 'scaled_markdown.core.parser.node_children'

local DESTINATION_NODE_TYPE = 'link_destination'
local LABEL_NODE_TYPE = 'link_label'
local TEXT_NODE_TYPE = 'link_text'
local EMAIL_SCHEME = 'mailto:'
local ANGLE_BRACKETS_PATTERN = '^<(.*)>$'
local AUTOLINK_DELIMITER_WIDTH = 1
local IMAGE_NODE_TYPE = 'image'

---@alias LinkDestinationReaderProps fun(node: TSNode, buf: integer): string?

---@class LinkAtCursorProps
---@field destination string
---@field is_image boolean

---@class link_at_cursor
local link_at_cursor = {}

---@param node TSNode?
---@param buf integer
---@return string?
local function node_text(node, buf)
  return node and vim.treesitter.get_node_text(node, buf) or nil
end

---@param node TSNode
---@param buf integer
---@return string?
local function read_destination(node, buf)
  local text =
    node_text(node_children.find_by_type(node, DESTINATION_NODE_TYPE), buf)
  return text and (text:match(ANGLE_BRACKETS_PATTERN) or text)
end

---@param node TSNode
---@param buf integer
---@return string?
local function read_full_reference(node, buf)
  local label =
    node_text(node_children.find_by_type(node, LABEL_NODE_TYPE), buf)
  return label and link_reference_index.find(buf, label)
end

---@param node TSNode
---@param buf integer
---@return string?
local function read_text_reference(node, buf)
  local text = node_text(node_children.find_by_type(node, TEXT_NODE_TYPE), buf)
  return text and link_reference_index.find(buf, text)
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
---@return string
local function read_email_autolink(node, buf)
  return EMAIL_SCHEME .. read_autolink(node, buf)
end

---@type table<string, LinkDestinationReaderProps>
local READER_BY_NODE_TYPE = {
  inline_link = read_destination,
  image = read_destination,
  full_reference_link = read_full_reference,
  collapsed_reference_link = read_text_reference,
  shortcut_link = read_text_reference,
  uri_autolink = read_autolink,
  email_autolink = read_email_autolink,
}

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
    local read = READER_BY_NODE_TYPE[node:type()]
    local destination = read and read(node, buf)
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
