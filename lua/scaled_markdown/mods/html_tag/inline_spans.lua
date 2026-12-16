local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'
local html_highlight = require 'scaled_markdown.core.html.html_highlight'
local html_inline_tags = require 'scaled_markdown.core.html.html_inline_tags'
local html_picture_source =
  require 'scaled_markdown.core.html.html_picture_source'
local html_picture_tag = require 'scaled_markdown.core.html.html_picture_tag'
local image_span = require 'scaled_markdown.core.image.image_span'
local markdown_tree = require 'scaled_markdown.core.parser.markdown_tree'

local IMAGE_TAG_PATTERN = '<[iI][mM][gG][%s/>]'

---@class html_tag_inline_spans
local html_tag_inline_spans = {}

---@param tag HtmlTagProps
---@param source_by_image_tag table<HtmlTagProps, string>
---@param context_dto HtmlTagContextDto
---@return InlineSpanProps
local function build_span(tag, source_by_image_tag, context_dto)
  local style = html_element_config.resolve(context_dto.mod_config, tag.name)
  local label = html_picture_tag.label(tag)
  local request = html_picture_tag.to_request(tag, source_by_image_tag)
  return image_span.build(context_dto.buf, {
    start_col = tag.start_col,
    end_col = tag.end_col,
    label = label,
    src = request.src,
    width = request.width,
    height = request.height,
    chunks = {
      {
        (style.icon or '') .. label,
        highlight_override.group(html_highlight.GROUPS.ICON, style),
      },
    },
  })
end

---@param text string
---@param mod_context_dto RenderContextDto<ModConfigProps>
---@return InlineSpanProps[]
function html_tag_inline_spans.read(text, mod_context_dto)
  ---@type HtmlTagContextDto
  local context_dto = mod_context_dto
  if
    not text:find(IMAGE_TAG_PATTERN)
    or not html_element_config.is_enabled(
      context_dto.mod_config,
      html_element_config.IMAGE_ELEMENT
    )
  then
    return {}
  end
  local tags = html_inline_tags.collect(
    markdown_tree.inline_root(text),
    text,
    function() return text end
  )
  local source_by_image_tag = html_picture_source.collect(tags)
  ---@type InlineSpanProps[]
  local spans = {}
  for _, tag in ipairs(tags) do
    if tag.name == html_element_config.IMAGE_ELEMENT then
      spans[#spans + 1] = build_span(tag, source_by_image_tag, context_dto)
    end
  end
  return spans
end

return html_tag_inline_spans
