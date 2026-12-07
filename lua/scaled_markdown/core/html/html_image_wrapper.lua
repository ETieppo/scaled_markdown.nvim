local HTML_TAG_KIND_ENUM =
  require 'scaled_markdown.core.enums.html_tag_kind_enum'
local image_prefix = require 'scaled_markdown.core.image.image_prefix'
local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'
local html_picture_tag = require 'scaled_markdown.core.html.html_picture_tag'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class html_image_wrapper
local html_image_wrapper = {}

---@param tag HtmlTagProps
---@param image_tag HtmlTagProps
---@param mod_config HtmlRenderConfigProps
---@return boolean
local function is_invisible(tag, image_tag, mod_config)
  if tag == image_tag then return true end
  return tag.name ~= nil
    and tag.name ~= html_element_config.IMAGE_ELEMENT
    and tag.kind ~= HTML_TAG_KIND_ENUM.COMMENT
    and tag.start_row == tag.end_row
    and html_element_config.is_enabled(mod_config, tag.name)
end

---@param image_tag HtmlTagProps
---@param tags HtmlTagProps[]
---@param line string
---@param mod_config HtmlRenderConfigProps
---@return ImageWrapperProps?
function html_image_wrapper.find(image_tag, tags, line, mod_config)
  local row = image_tag.start_row
  local visible_text = line
  for _, tag in ipairs(tags) do
    if tag.start_row <= row and row <= tag.end_row then
      if not is_invisible(tag, image_tag, mod_config) then return nil end
      visible_text = html_picture_tag.blank_out(visible_text, tag)
    end
  end
  local prefix_length = image_prefix.measure(line)
  if not utf8_text.is_blank(visible_text:sub(prefix_length + 1)) then
    return nil
  end
  return { start_col = prefix_length, end_col = #line:match '^.*%S' }
end

return html_image_wrapper
