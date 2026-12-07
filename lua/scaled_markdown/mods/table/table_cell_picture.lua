local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'
local html_picture_source =
  require 'scaled_markdown.core.html.html_picture_source'
local html_picture_tag = require 'scaled_markdown.core.html.html_picture_tag'
local html_tag_scanner = require 'scaled_markdown.core.html.html_tag_scanner'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@type string[]
local MARKDOWN_PATTERNS = {
  '^!%b[](%b())$',
  '^%[!%b[](%b())%]%b()$',
}

---@class table_cell_picture
local table_cell_picture = {}

---@param text string
---@return PictureRequestProps?
local function parse_markdown(text)
  for _, pattern in ipairs(MARKDOWN_PATTERNS) do
    local target = (text:match(pattern) or ''):sub(2, -2)
    local src = target:match '^%s*(%b<>)' or target:match '^%s*(%S+)'
    if src then return { src = src } end
  end
  return nil
end

---@param text string
---@return PictureRequestProps?
local function parse_html(text)
  local tags = html_tag_scanner.scan(text, 0, 0)
  ---@type HtmlTagProps?
  local picture_tag = nil
  local visible_text = text
  for _, tag in ipairs(tags) do
    if tag.name == html_element_config.IMAGE_ELEMENT then
      if picture_tag then return nil end
      picture_tag = tag
    end
    visible_text = html_picture_tag.blank_out(visible_text, tag)
  end
  if not picture_tag or not utf8_text.is_blank(visible_text) then return nil end
  return html_picture_tag.to_request(
    picture_tag,
    html_picture_source.collect(tags)
  )
end

---@param cell_text string
---@return PictureRequestProps?
function table_cell_picture.parse(cell_text)
  return parse_markdown(cell_text) or parse_html(cell_text)
end

return table_cell_picture
