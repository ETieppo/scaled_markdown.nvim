local html_alignment = require 'scaled_markdown.core.html.html_alignment'
local node_width = require 'scaled_markdown.core.render.node_width'
local shared_text_area = require 'scaled_markdown.core.render.shared_text_area'

---@class heading_alignment
local heading_alignment = {}

---@param heading_dto HeadingDto
---@param style_props HeadProps
---@param context_dto HeadingContextDto
---@param content_width integer
---@return integer
function heading_alignment.center_offset(
  heading_dto,
  style_props,
  context_dto,
  content_width
)
  local row, start_col = heading_dto.row, heading_dto.start_col
  local end_col = #context_dto.line_at(row)
  if
    not html_alignment.is_centered(context_dto.buf, row, start_col, end_col)
  then
    return 0
  end
  local area = shared_text_area.resolve(context_dto)
  local width = node_width.resolve(area.width, style_props)
  return math.max(0, node_width.center(width, content_width) - start_col)
end

return heading_alignment
