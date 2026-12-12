local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local config_toggle = require 'scaled_markdown.core.config.config_toggle'
local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local decorated_label = require 'scaled_markdown.core.render.decorated_label'
local node_children = require 'scaled_markdown.core.parser.node_children'
local node_range = require 'scaled_markdown.core.parser.node_range'
local LINK_CAPTURE_ENUM = require 'scaled_markdown.mods.link.link_capture_enum'
local link_highlight = require 'scaled_markdown.mods.link.highlight'

local LINK_TEXT_NODE_TYPE = 'link_text'

---@alias LinkContextProps RenderContextProps<LinkConfigProps>

---@class link_render
local link_render = {}

---@param link_capture_dto CaptureProps
---@param context_dto LinkContextProps
local function render_labeled_link(link_capture_dto, context_dto)
  if not config_toggle.is_enabled(context_dto.mod_config) then return end
  local text_node =
    node_children.find_by_type(link_capture_dto.node, LINK_TEXT_NODE_TYPE)
  if not text_node then return end
  decorated_label.render(
    context_dto.writer,
    link_capture_dto,
    node_range.of(text_node),
    context_dto.mod_config.icon,
    highlight_override.group(link_highlight.GROUPS.ICON, context_dto.mod_config),
    highlight_override.group(link_highlight.GROUPS.TEXT, context_dto.mod_config)
  )
end

---@param capture_dto CaptureProps
---@param context_dto LinkContextProps
local function render_autolink(capture_dto, context_dto)
  local autolink_props = context_dto.mod_config.autolink
    or context_dto.mod_config
  if not config_toggle.is_enabled(autolink_props) then return end
  local row = capture_dto.start_row
  decorated_label.render(
    context_dto.writer,
    capture_dto,
    {
      start_row = row,
      start_col = capture_dto.start_col
        + CORE_CONSTANTS.AUTOLINK_DELIMITER_WIDTH,
      end_row = row,
      end_col = capture_dto.end_col - CORE_CONSTANTS.AUTOLINK_DELIMITER_WIDTH,
    },
    autolink_props.icon,
    highlight_override.group(link_highlight.GROUPS.ICON, autolink_props),
    highlight_override.group(link_highlight.GROUPS.TEXT, autolink_props)
  )
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function link_render.render(capture_dto, mod_context_dto)
  ---@type LinkContextProps
  local context_dto = mod_context_dto
  if capture_dto.name == LINK_CAPTURE_ENUM.AUTOLINK then
    render_autolink(capture_dto, context_dto)
  else
    render_labeled_link(capture_dto, context_dto)
  end
end

return link_render
