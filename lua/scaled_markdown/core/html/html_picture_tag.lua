local HTML_TAG_KIND_ENUM =
  require 'scaled_markdown.core.enums.html_tag_kind_enum'
local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'

local BLANK = ' '
local VIDEO_ELEMENT = 'video'

---@class html_picture_tag
local html_picture_tag = {}

---@param tag HtmlTagProps
---@return boolean
function html_picture_tag.is_picture(tag)
  return tag.name == html_element_config.IMAGE_ELEMENT
    or (tag.name == VIDEO_ELEMENT and tag.kind ~= HTML_TAG_KIND_ENUM.CLOSING)
end

---@param text string
---@param tag HtmlTagProps
---@return string
function html_picture_tag.blank_out(text, tag)
  return text:sub(1, tag.start_col)
    .. BLANK:rep(tag.end_col - tag.start_col)
    .. text:sub(tag.end_col + 1)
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
    video = tag.name == VIDEO_ELEMENT and {
      autoplay = attributes.autoplay ~= nil,
      loop = attributes.loop ~= nil,
    } or nil,
  }
end

return html_picture_tag
