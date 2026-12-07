local HTML_TAG_KIND_ENUM =
  require 'scaled_markdown.core.enums.html_tag_kind_enum'
local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'

local PICTURE_ELEMENT = 'picture'
local SOURCE_ELEMENT = 'source'
local MEDIA_ATTRIBUTE = 'media'
local SOURCE_SET_ATTRIBUTE = 'srcset'
local COLOR_SCHEME_PATTERN =
  '^%s*%(%s*prefers%-color%-scheme%s*:%s*(%a+)%s*%)%s*$'
local FIRST_CANDIDATE_PATTERN = '^%s*([^%s,]+)'

---@class html_picture_source
local html_picture_source = {}

---@param tag HtmlTagProps
---@return string?
local function current_theme_source(tag)
  local media = (tag.attributes[MEDIA_ATTRIBUTE] or ''):lower()
  if media:match(COLOR_SCHEME_PATTERN) ~= vim.o.background then return nil end
  return (tag.attributes[SOURCE_SET_ATTRIBUTE] or ''):match(
    FIRST_CANDIDATE_PATTERN
  )
end

---@param tags HtmlTagProps[]
---@return table<HtmlTagProps, string>
function html_picture_source.collect(tags)
  ---@type table<HtmlTagProps, string>
  local source_by_image_tag = {}
  local is_in_picture = false
  ---@type string?
  local theme_source = nil
  for _, tag in ipairs(tags) do
    if tag.name == PICTURE_ELEMENT then
      is_in_picture = tag.kind == HTML_TAG_KIND_ENUM.OPENING
      theme_source = nil
    elseif is_in_picture and tag.name == SOURCE_ELEMENT then
      theme_source = theme_source or current_theme_source(tag)
    elseif is_in_picture and tag.name == html_element_config.IMAGE_ELEMENT then
      source_by_image_tag[tag] = theme_source
    end
  end
  return source_by_image_tag
end

return html_picture_source
