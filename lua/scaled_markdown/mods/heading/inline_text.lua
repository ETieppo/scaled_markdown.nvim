local RENDERER_ENUM = require 'scaled_markdown.core.enums.renderer_enum'
local graphics_inlay = require 'scaled_markdown.core.text_art.graphics_inlay'
local graphics_renderer =
  require 'scaled_markdown.core.text_art.graphics_renderer'
local magick_source = require 'scaled_markdown.core.image.magick_source'

---@class heading_inline_text
local inline_text = {}

---@param text string
---@param spans InlineSpanProps[]
---@param replace fun(span: InlineSpanProps, index: integer): string
---@return string
local function substitute(text, spans, replace)
  ---@type string[]
  local parts = {}
  local next_index = 1
  for index, span in ipairs(spans) do
    parts[#parts + 1] = text:sub(next_index, span.start_index - 1)
    parts[#parts + 1] = replace(span, index)
    next_index = span.end_index + 1
  end
  parts[#parts + 1] = text:sub(next_index)
  return table.concat(parts)
end

---@param text string
---@param spans InlineSpanProps[]
---@return string
function inline_text.to_plain(text, spans)
  return substitute(text, spans, function(span) return span.text end)
end

---@param text string
---@param spans InlineSpanProps[]
---@param style_by_renderer table<RendererEnum, TextArtStyleProps>
function inline_text.add_pictures(text, spans, style_by_renderer)
  local style = style_by_renderer[RENDERER_ENUM.GRAPHICS]
  if
    #spans == 0
    or not style
    or not graphics_renderer.is_available()
    or not magick_source.is_available()
  then
    return
  end
  local options =
    graphics_inlay.picture_options(graphics_renderer.font_size(style))
  ---@type string[]
  local paths = {}
  for _, span in ipairs(spans) do
    local source = span.request_picture(options)
    if source then paths[#paths + 1] = source.path end
  end
  if #paths < #spans then return end
  style.inlay_paths = paths
  style.inlay_text = substitute(
    text,
    spans,
    function(_, index) return graphics_inlay.character(index) end
  )
end

return inline_text
