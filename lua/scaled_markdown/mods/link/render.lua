local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local image_link = require 'scaled_markdown.core.image.image_link'
local node_children = require 'scaled_markdown.core.parser.node_children'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local inline_virtual_text =
  require 'scaled_markdown.core.render.inline_virtual_text'
local LINK_CAPTURE_ENUM = require 'scaled_markdown.mods.link.link_capture_enum'
local link_highlight = require 'scaled_markdown.mods.link.highlight'

local AUTOLINK_DELIMITER_WIDTH = 1
local LINK_TEXT_NODE_TYPE = 'link_text'

---@alias LinkContextProps RenderContextProps<LinkConfigProps>

---@class link_render
local link_render = {}

---@param link_capture_dto CaptureProps
---@param context_dto LinkContextProps
local function render_labeled_link(link_capture_dto, context_dto)
  if context_dto.mod_config.enabled == false then return end
  local text_node =
    node_children.find_by_type(link_capture_dto.node, LINK_TEXT_NODE_TYPE)
  if not text_node then return end
  local text_start_row, text_start_col, text_end_row, text_end_col =
    text_node:range()
  local writer = context_dto.writer
  if not image_link.holds_picture(context_dto, text_node) then
    inline_virtual_text.add(
      writer,
      link_capture_dto.start_row,
      link_capture_dto.start_col,
      context_dto.mod_config.icon,
      highlight_override.group(
        link_highlight.GROUPS.ICON,
        context_dto.mod_config
      )
    )
  end
  concealed_range.hide(
    writer,
    link_capture_dto.start_row,
    link_capture_dto.start_col,
    text_start_row,
    text_start_col
  )
  highlighted_range.apply(
    writer,
    text_start_row,
    text_start_col,
    text_end_row,
    text_end_col,
    highlight_override.group(link_highlight.GROUPS.TEXT, context_dto.mod_config)
  )
  concealed_range.hide(
    writer,
    text_end_row,
    text_end_col,
    link_capture_dto.end_row,
    link_capture_dto.end_col
  )
end

---@param capture_dto CaptureProps
---@param context_dto LinkContextProps
local function render_autolink(capture_dto, context_dto)
  local autolink_props = context_dto.mod_config.autolink
    or context_dto.mod_config
  if autolink_props.enabled == false then return end
  local writer = context_dto.writer
  local row, start_col, end_col =
    capture_dto.start_row, capture_dto.start_col, capture_dto.end_col
  inline_virtual_text.add(
    writer,
    row,
    start_col,
    autolink_props.icon,
    highlight_override.group(link_highlight.GROUPS.ICON, autolink_props)
  )
  concealed_range.hide(
    writer,
    row,
    start_col,
    row,
    start_col + AUTOLINK_DELIMITER_WIDTH
  )
  highlighted_range.apply(
    writer,
    row,
    start_col + AUTOLINK_DELIMITER_WIDTH,
    row,
    end_col - AUTOLINK_DELIMITER_WIDTH,
    highlight_override.group(link_highlight.GROUPS.TEXT, autolink_props)
  )
  concealed_range.hide(
    writer,
    row,
    end_col - AUTOLINK_DELIMITER_WIDTH,
    row,
    end_col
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
