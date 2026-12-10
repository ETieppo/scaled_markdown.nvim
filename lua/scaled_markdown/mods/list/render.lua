local config_toggle = require 'scaled_markdown.core.config.config_toggle'
local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local LIST_CAPTURE_ENUM = require 'scaled_markdown.mods.list.list_capture_enum'
local level_config = require 'scaled_markdown.mods.list.level_config'
local list_highlight = require 'scaled_markdown.mods.list.highlight'
local node_ancestors = require 'scaled_markdown.core.parser.node_ancestors'

local LIST_NODE_TYPE = 'list'
local BULLET_CHARACTER_PATTERN = '[-+*]'

---@alias ListContextProps RenderContextProps<ListConfigProps>

---@class list_render
local list_render = {}

---@param node TSNode
---@return integer
local function count_list_depth(node)
  return math.max(1, node_ancestors.count_of_type(node, LIST_NODE_TYPE))
end

---@param capture_dto CaptureProps
---@param context_dto ListContextProps
local function render_bullet(capture_dto, context_dto)
  local bullet_offset = capture_dto.text:find(BULLET_CHARACTER_PATTERN)
  if not bullet_offset then return end
  local level_props = level_config.resolve(
    context_dto.mod_config,
    count_list_depth(capture_dto.node)
  )
  if not config_toggle.is_enabled(level_props) or not level_props.icon then
    return
  end
  context_dto.writer.set_extmark(
    capture_dto.start_row,
    capture_dto.start_col + bullet_offset - 1,
    {
      virt_text = {
        {
          level_props.icon,
          highlight_override.group(list_highlight.GROUPS.BULLET, level_props),
        },
      },
      virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.OVERLAY,
    }
  )
end

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function list_render.render(capture_dto, mod_context_dto)
  ---@type ListContextProps
  local context_dto = mod_context_dto
  if capture_dto.name == LIST_CAPTURE_ENUM.BULLET then
    render_bullet(capture_dto, context_dto)
    return
  end
  highlighted_range.apply_range(
    context_dto.writer,
    capture_dto,
    highlight_override.group(
      list_highlight.GROUPS.ORDERED,
      level_config.resolve(
        context_dto.mod_config,
        count_list_depth(capture_dto.node)
      )
    )
  )
end

return list_render
