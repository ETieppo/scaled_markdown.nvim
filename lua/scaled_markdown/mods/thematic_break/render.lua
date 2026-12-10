local VIRTUAL_TEXT_POSITION_ENUM =
  require 'scaled_markdown.core.enums.virtual_text_position_enum'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local node_width = require 'scaled_markdown.core.render.node_width'

---@alias ThematicBreakContextProps RenderContextProps<ThematicBreakConfigProps>

---@class thematic_break_render
local thematic_break_render = {}

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function thematic_break_render.render(capture_dto, mod_context_dto)
  ---@type ThematicBreakContextProps
  local context_dto = mod_context_dto
  local width =
    node_width.resolve(context_dto.text_area_width, context_dto.mod_config)
  local line_width = math.max(1, width - capture_dto.start_col)
  local line_text = string.rep(context_dto.mod_config.character, line_width)
  context_dto.writer.set_extmark(capture_dto.start_row, capture_dto.start_col, {
    virt_text = gradient_chunks.from_text(
      line_text,
      nil,
      context_dto.mod_config
    ),
    virt_text_pos = VIRTUAL_TEXT_POSITION_ENUM.OVERLAY,
  })
end

return thematic_break_render
