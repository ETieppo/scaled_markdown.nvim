local html_element_renderer =
  require 'scaled_markdown.core.html.html_element_renderer'
local html_tag_scanner = require 'scaled_markdown.core.html.html_tag_scanner'

---@alias HtmlBlockContextDto RenderContextDto<HtmlBlockConfigProps>

---@class html_block_render
local html_block_render = {}

---@param capture_dto CaptureDto
---@param mod_context_dto RenderContextDto<ModConfigProps>
function html_block_render.render(capture_dto, mod_context_dto)
  ---@type HtmlBlockContextDto
  local context_dto = mod_context_dto
  local tags = html_tag_scanner.scan(
    capture_dto.text,
    capture_dto.start_row,
    capture_dto.start_col
  )
  if #tags == 0 then return end
  html_element_renderer.render(tags, context_dto)
end

return html_block_render
