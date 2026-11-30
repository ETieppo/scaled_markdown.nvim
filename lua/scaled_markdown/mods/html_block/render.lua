local html_element_renderer =
  require 'scaled_markdown.core.html.html_element_renderer'
local html_tag_scanner =
  require 'scaled_markdown.mods.html_block.html_tag_scanner'

---@alias HtmlBlockContextProps RenderContextProps<HtmlBlockConfigProps>

---@class html_block_render
local html_block_render = {}

---@param capture_dto CaptureProps
---@param mod_context_dto RenderContextProps<ModConfigProps>
function html_block_render.render(capture_dto, mod_context_dto)
  ---@type HtmlBlockContextProps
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
