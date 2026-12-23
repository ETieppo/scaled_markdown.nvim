local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local TEXT_CAPTURE_ENUM = require 'scaled_markdown.mods.text.enums.capture_enum'
local text_highlight = require 'scaled_markdown.mods.text.highlight'

---@alias TextContextDto RenderContextDto<TextConfigProps>

---@class text_render
local text_render = {}

---@param capture_dto CaptureDto
---@param mod_context_dto RenderContextDto<ModConfigProps>
function text_render.render(capture_dto, mod_context_dto)
  ---@type TextContextDto
  local context_dto = mod_context_dto
  if capture_dto.name == TEXT_CAPTURE_ENUM.DELIMITER then
    if context_dto.mod_config.conceal_delimiters then
      concealed_range.hide_range(context_dto.writer, capture_dto)
    end
    return
  end
  local highlight_group =
    text_highlight.capture_group(capture_dto.name, context_dto.mod_config)
  if not highlight_group then return end
  highlighted_range.apply_range(
    context_dto.writer,
    capture_dto,
    highlight_group
  )
end

return text_render
