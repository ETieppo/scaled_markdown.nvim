local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local LINK_CAPTURE_ENUM = require 'scaled_markdown.mods.link.enums.capture_enum'
local config_toggle = require 'scaled_markdown.core.config.config_toggle'
local node_children = require 'scaled_markdown.core.parser.node_children'
local node_range = require 'scaled_markdown.core.parser.node_range'

local LINK_TEXT_NODE_TYPE = 'link_text'

---@class LinkLabelProps
---@field range TextRangeProps
---@field kind_props LinkKindProps

---@class link_label
local link_label = {}

---@param node TSNode
---@return TextRangeProps
local function autolink_range(node)
  local range = node_range.of(node)
  range.start_col = range.start_col + CORE_CONSTANTS.AUTOLINK_DELIMITER_WIDTH
  range.end_col = range.end_col - CORE_CONSTANTS.AUTOLINK_DELIMITER_WIDTH
  return range
end

---@param capture_name string
---@param node TSNode
---@param mod_config LinkConfigProps
---@return LinkLabelProps?
function link_label.find(capture_name, node, mod_config)
  local is_autolink = capture_name == LINK_CAPTURE_ENUM.AUTOLINK
  local kind_props = is_autolink and mod_config.autolink or mod_config
  if not config_toggle.is_enabled(kind_props) then return nil end
  if is_autolink then
    return { range = autolink_range(node), kind_props = kind_props }
  end
  local text_node = node_children.find_by_type(node, LINK_TEXT_NODE_TYPE)
  if not text_node then return nil end
  return { range = node_range.of(text_node), kind_props = kind_props }
end

return link_label
