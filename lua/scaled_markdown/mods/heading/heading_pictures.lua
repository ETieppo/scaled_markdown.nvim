local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local config_store = require 'scaled_markdown.core.config.config_store'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local inline_text = require 'scaled_markdown.mods.heading.inline_text'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

---@type number[]
local CSS_FONT_SIZE_BY_LEVEL = { 32, 24, 20, 16, 14, 13.6 }

---@class HeadingPictureProps
---@field request PictureRequestProps
---@field start_col integer
---@field end_col integer

---@class heading_pictures
local heading_pictures = {}

---@param heading_dto HeadingDto
---@param source_text string
---@param context_dto HeadingContextDto
---@return integer
local function find_text_col(heading_dto, source_text, context_dto)
  local text_start = context_dto
    .line_at(heading_dto.row)
    :find(source_text, heading_dto.start_col + 1, true)
  return text_start and text_start - 1 or heading_dto.start_col
end

---@param heading_dto HeadingDto
---@param source_text string
---@param spans InlineSpanProps[]
---@param style_by_renderer table<RendererEnum, TextArtStyleProps>
---@param available_width integer
---@param context_dto HeadingContextDto
---@return HeadingPictureProps[] pictures_below
function heading_pictures.add(
  heading_dto,
  source_text,
  spans,
  style_by_renderer,
  available_width,
  context_dto
)
  if #spans == 0 then return {} end
  local inlaid_spans, large_spans =
    inline_text.add_pictures(source_text, spans, style_by_renderer, {
      css_font_size = CSS_FONT_SIZE_BY_LEVEL[heading_dto.level],
      max_width = math.floor(
        available_width * terminal_cell_size.resolve().width
      ),
    })
  local text_col = find_text_col(heading_dto, source_text, context_dto)
  if config_store.get().renderer == RENDERER_ENUM.GRAPHICS then
    for _, span in ipairs(inlaid_spans) do
      inlaid_picture_registry.add(
        context_dto.buf,
        heading_dto.row,
        text_col + span.start_index - 1
      )
    end
  end
  ---@type HeadingPictureProps[]
  local pictures_below = {}
  for _, span in ipairs(large_spans) do
    pictures_below[#pictures_below + 1] = span.picture
      and {
        request = span.picture,
        start_col = text_col + span.start_index - 1,
        end_col = text_col + span.end_index,
      }
  end
  return pictures_below
end

return heading_pictures
