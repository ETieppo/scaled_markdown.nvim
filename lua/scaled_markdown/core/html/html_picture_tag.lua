local BLANK = ' '

---@class html_picture_tag
local html_picture_tag = {}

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
  }
end

return html_picture_tag
