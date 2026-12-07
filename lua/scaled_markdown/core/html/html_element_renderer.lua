local highlight_override =
  require 'scaled_markdown.core.highlight.highlight_override'
local HTML_TAG_KIND_ENUM =
  require 'scaled_markdown.core.enums.html_tag_kind_enum'
local concealed_range = require 'scaled_markdown.core.render.concealed_range'
local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'
local html_element_pairer =
  require 'scaled_markdown.core.html.html_element_pairer'
local html_empty_row_concealer =
  require 'scaled_markdown.core.html.html_empty_row_concealer'
local html_highlight = require 'scaled_markdown.core.html.html_highlight'
local highlighted_range =
  require 'scaled_markdown.core.render.highlighted_range'
local html_image_wrapper =
  require 'scaled_markdown.core.html.html_image_wrapper'
local html_picture_source =
  require 'scaled_markdown.core.html.html_picture_source'
local image_block = require 'scaled_markdown.core.image.image_block'
local inline_virtual_text =
  require 'scaled_markdown.core.render.inline_virtual_text'

---@type string[]
local IMAGE_LABEL_ATTRIBUTES = { 'alt', 'title' }
local IMAGE_SOURCE_ATTRIBUTE = 'src'
local IMAGE_WIDTH_ATTRIBUTE = 'width'
local IMAGE_HEIGHT_ATTRIBUTE = 'height'
local NORMAL_HIGHLIGHT = 'Normal'

---@class html_element_renderer
local html_element_renderer = {}

---@param tag HtmlTagProps
---@return string
local function resolve_image_label(tag)
  for _, attribute_name in ipairs(IMAGE_LABEL_ATTRIBUTES) do
    local label = tag.attributes[attribute_name]
    if label and label ~= '' then return label end
  end
  return vim.fs.basename(tag.attributes[IMAGE_SOURCE_ATTRIBUTE] or '')
end

---@param state HtmlRenderStateProps
---@param row integer
---@param col integer
---@param text string
---@param highlight_group string
local function add_anchored_text(state, row, col, text, highlight_group)
  if state.picture_rows[row] then return end
  state.anchored_rows[row] = true
  inline_virtual_text.add(state.writer, row, col, text, highlight_group)
end

---@param state HtmlRenderStateProps
---@param tag HtmlTagProps
local function hide_tag(state, tag)
  state.hidden_tags[#state.hidden_tags + 1] = tag
  concealed_range.hide(
    state.writer,
    tag.start_row,
    tag.start_col,
    tag.end_row,
    tag.end_col
  )
end

---@param state HtmlRenderStateProps
---@param tag HtmlTagProps
---@return boolean
local function draw_picture(state, tag)
  if tag.start_row ~= tag.end_row then return false end
  local is_drawn = image_block.render(state.context, {
    row = tag.start_row,
    start_col = tag.start_col,
    end_col = tag.end_col,
    wrapper = html_image_wrapper.find(
      tag,
      state.tags,
      state.context.line_at(tag.start_row),
      state.mod_config
    ),
    src = state.source_by_image_tag[tag]
      or tag.attributes[IMAGE_SOURCE_ATTRIBUTE],
    width = tag.attributes[IMAGE_WIDTH_ATTRIBUTE],
    height = tag.attributes[IMAGE_HEIGHT_ATTRIBUTE],
  })
  if is_drawn then
    state.anchored_rows[tag.start_row] = true
    state.picture_rows[tag.start_row] = true
  end
  return is_drawn
end

---@param state HtmlRenderStateProps
---@param tag HtmlTagProps
local function render_comment(state, tag)
  if state.mod_config.conceal_comments then
    hide_tag(state, tag)
    return
  end
  highlighted_range.apply(
    state.writer,
    tag.start_row,
    tag.start_col,
    tag.end_row,
    tag.end_col,
    highlight_override.group(html_highlight.GROUPS.COMMENT, state.mod_config)
  )
end

---@param state HtmlRenderStateProps
---@param tag HtmlTagProps
local function render_tag(state, tag)
  if tag.kind == HTML_TAG_KIND_ENUM.COMMENT then
    render_comment(state, tag)
    return
  end
  if not html_element_config.is_enabled(state.mod_config, tag.name) then
    return
  end
  if tag.name == html_element_config.IMAGE_ELEMENT then
    if draw_picture(state, tag) then return end
    local image_style = html_element_config.resolve(state.mod_config, tag.name)
    add_anchored_text(
      state,
      tag.start_row,
      tag.start_col,
      (image_style.icon or '') .. resolve_image_label(tag),
      highlight_override.group(html_highlight.GROUPS.ICON, image_style)
    )
  end
  hide_tag(state, tag)
end

---@param element HtmlElementProps
---@return boolean
local function has_content(element)
  local opening_tag, closing_tag = element.opening_tag, element.closing_tag
  if not closing_tag then return false end
  return opening_tag.end_row < closing_tag.start_row
    or opening_tag.end_col < closing_tag.start_col
end

---@param style HtmlElementStyleProps
---@return string?
local function resolve_content_group(style)
  if style.highlight then
    return highlight_override.group(style.highlight, style)
  end
  if style.fg or style.bg then
    return highlight_override.group(NORMAL_HIGHLIGHT, style)
  end
  return nil
end

---@param state HtmlRenderStateProps
---@param element HtmlElementProps
---@param style HtmlElementStyleProps
local function render_styled_content(state, element, style)
  local opening_tag = element.opening_tag
  local closing_tag = element.closing_tag --[[@as HtmlTagProps]]
  local content_group = resolve_content_group(style)
  if content_group then
    highlighted_range.apply(
      state.writer,
      opening_tag.end_row,
      opening_tag.end_col,
      closing_tag.start_row,
      closing_tag.start_col,
      content_group
    )
  end
  if style.padding and style.padding ~= '' then
    local padding_highlight = content_group
      or highlight_override.group(html_highlight.GROUPS.ICON, style)
    add_anchored_text(
      state,
      opening_tag.end_row,
      opening_tag.end_col,
      style.padding,
      padding_highlight
    )
    add_anchored_text(
      state,
      closing_tag.start_row,
      closing_tag.start_col,
      style.padding,
      padding_highlight
    )
  end
end

---@param state HtmlRenderStateProps
---@param element HtmlElementProps
local function render_element(state, element)
  if not has_content(element) then return end
  local style = html_element_config.resolve(state.mod_config, element.name)
  if style.enabled == false then return end
  if style.icon and style.icon ~= '' then
    add_anchored_text(
      state,
      element.opening_tag.start_row,
      element.opening_tag.start_col,
      style.icon,
      highlight_override.group(html_highlight.GROUPS.ICON, style)
    )
  end
  render_styled_content(state, element, style)
end

---@param tags HtmlTagProps[]
---@param context_dto RenderContextProps<HtmlRenderConfigProps>
function html_element_renderer.render(tags, context_dto)
  ---@type HtmlRenderStateProps
  local state = {
    writer = context_dto.writer,
    mod_config = context_dto.mod_config,
    context = context_dto,
    elements = html_element_pairer.pair(tags),
    tags = tags,
    source_by_image_tag = html_picture_source.collect(tags),
    picture_rows = {},
    hidden_tags = {},
    anchored_rows = {},
  }
  for _, tag in ipairs(tags) do
    render_tag(state, tag)
  end
  for _, element in ipairs(state.elements) do
    render_element(state, element)
  end
  html_empty_row_concealer.conceal(state, context_dto.line_at)
end

return html_element_renderer
