local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local LIST_CAPTURE_ENUM = require 'scaled_markdown.mods.list.list_capture_enum'
local level_config = require 'scaled_markdown.mods.list.level_config'
local list_highlight = require 'scaled_markdown.mods.list.highlight'

local LIST_NODE_TYPE = 'list'
local BULLET_CHARACTER_PATTERN = '[-+*]'

---@alias ListContextProps RenderContextProps<ListConfigProps>

---@class list_render
local list_render = {}

---@param node TSNode
---@return integer
local function count_list_depth(node)
  local depth = 0
  local ancestor = node:parent()
  while ancestor do
    if ancestor:type() == LIST_NODE_TYPE then depth = depth + 1 end
    ancestor = ancestor:parent()
  end
  return math.max(1, depth)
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
  if level_props.enabled == false or not level_props.icon then return end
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
      virt_text_pos = 'overlay',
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
  highlighted_range.apply(
    context_dto.writer,
    capture_dto.start_row,
    capture_dto.start_col,
    capture_dto.end_row,
    capture_dto.end_col,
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
