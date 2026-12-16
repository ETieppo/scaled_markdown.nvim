local html_element_renderer =
  require 'scaled_markdown.core.html.html_element_renderer'
local html_inline_tags = require 'scaled_markdown.core.html.html_inline_tags'

---@alias HtmlTagContextDto RenderContextDto<HtmlTagConfigProps>

---@class html_tag_render
local html_tag_render = {}

---@param capture_dto CaptureDto
---@param mod_context_dto RenderContextDto<ModConfigProps>
function html_tag_render.render(capture_dto, mod_context_dto)
  ---@type HtmlTagContextDto
  local context_dto = mod_context_dto
  local tags = html_inline_tags.collect(
    capture_dto.node,
    context_dto.buf,
    context_dto.line_at
  )
  if #tags == 0 then return end
  html_element_renderer.render(tags, context_dto)
end

return html_tag_render
