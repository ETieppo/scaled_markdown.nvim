local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local config_store = require 'scaled_markdown.core.config.config_store'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local inline_text = require 'scaled_markdown.mods.heading.inline_text'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

---@type number[]
local CSS_FONT_SIZE_BY_LEVEL = { 32, 24, 20, 16, 14, 13.6 }

---@class heading_pictures
local heading_pictures = {}

---@param heading_dto HeadingDto
---@param source_text string
---@param spans InlineSpanProps[]
---@param context_dto HeadingContextDto
local function register(heading_dto, source_text, spans, context_dto)
  local text_start = context_dto
    .line_at(heading_dto.row)
    :find(source_text, heading_dto.start_col + 1, true)
  if not text_start then return end
  for _, span in ipairs(spans) do
    inlaid_picture_registry.add(
      context_dto.buf,
      heading_dto.row,
      text_start + span.start_index - 2
    )
  end
end

---@param heading_dto HeadingDto
---@param source_text string
---@param spans InlineSpanProps[]
---@param style_by_renderer table<RendererEnum, TextArtStyleProps>
---@param available_width integer
---@param context_dto HeadingContextDto
function heading_pictures.add(
  heading_dto,
  source_text,
  spans,
  style_by_renderer,
  available_width,
  context_dto
)
  local inlaid_spans =
    inline_text.add_pictures(source_text, spans, style_by_renderer, {
      css_font_size = CSS_FONT_SIZE_BY_LEVEL[heading_dto.level],
      max_width = math.floor(
        available_width * terminal_cell_size.resolve().width
      ),
    })
  if config_store.get().renderer == RENDERER_ENUM.GRAPHICS then
    register(heading_dto, source_text, inlaid_spans, context_dto)
  end
end

return heading_pictures
