local HTML_TAG_KIND_ENUM =
  require 'scaled_markdown.core.enums.html_tag_kind_enum'
local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'
local html_entity_decoder =
  require 'scaled_markdown.core.html.html_entity_decoder'

local BLANK = ' '
---@type string[]
local LABEL_ATTRIBUTES = { 'alt', 'title' }

---@class html_picture_tag
local html_picture_tag = {}

---@param tag HtmlTagProps
---@return boolean
function html_picture_tag.is_picture(tag)
  return tag.name == html_element_config.IMAGE_ELEMENT
    or (
      tag.name == html_element_config.VIDEO_ELEMENT
      and tag.kind ~= HTML_TAG_KIND_ENUM.CLOSING
    )
end

---@param tag HtmlTagProps
---@return string
function html_picture_tag.label(tag)
  for _, attribute_name in ipairs(LABEL_ATTRIBUTES) do
    local label = tag.attributes[attribute_name]
    if label and label ~= '' then return html_entity_decoder.decode(label) end
  end
  return vim.fs.basename(tag.attributes.src or '')
end

---@param text string
---@param tag HtmlTagProps
---@return string
function html_picture_tag.blank_out(text, tag)
  return text:sub(1, tag.start_col)
    .. BLANK:rep(tag.end_col - tag.start_col)
    .. text:sub(tag.end_col + 1)
end

---@param text string
---@param tags HtmlTagProps[]
---@return string
function html_picture_tag.blank_out_all(text, tags)
  local visible_text = text
  for _, tag in ipairs(tags) do
    visible_text = html_picture_tag.blank_out(visible_text, tag)
  end
  return visible_text
end

---@param tag HtmlTagProps
---@param source_by_image_tag table<HtmlTagProps, string>
---@return PictureRequestProps
function html_picture_tag.to_request(tag, source_by_image_tag)
  local attributes = tag.attributes
  return {
    src = source_by_image_tag[tag] or attributes.src,
    width = attributes.width,
    height = attributes.height,
    video = tag.name == html_element_config.VIDEO_ELEMENT and {
      autoplay = attributes.autoplay ~= nil,
      loop = attributes.loop ~= nil,
      muted = attributes.muted ~= nil or nil,
    } or nil,
  }
end

return html_picture_tag
