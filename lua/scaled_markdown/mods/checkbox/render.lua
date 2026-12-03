local CHECKBOX_CAPTURE_ENUM =
  require 'scaled_markdown.mods.checkbox.checkbox_capture_enum'
local checkbox_highlight = require 'scaled_markdown.mods.checkbox.highlight'

---@alias CheckboxContextProps RenderContextProps<CheckboxConfigProps>

---@class checkbox_render
local checkbox_render = {}

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function checkbox_render.render(capture_dto, mod_context_dto)
  ---@type CheckboxContextProps
  local context_dto = mod_context_dto
  local is_checked = capture_dto.name == CHECKBOX_CAPTURE_ENUM.CHECKED
  local mod_config = context_dto.mod_config
  local state_props = (
    is_checked and mod_config.checked or mod_config.unchecked
  ) or mod_config
  if state_props.enabled == false then return end
  context_dto.writer.set_extmark(capture_dto.start_row, capture_dto.start_col, {
    end_row = capture_dto.end_row,
    end_col = capture_dto.end_col,
    conceal = state_props.icon,
    hl_group = is_checked and checkbox_highlight.GROUPS.CHECKED
      or checkbox_highlight.GROUPS.UNCHECKED,
  })
end

return checkbox_render
