local html_element_config =
  require 'scaled_markdown.core.html.html_element_config'
local html_picture_source =
  require 'scaled_markdown.core.html.html_picture_source'
local html_tag_scanner = require 'scaled_markdown.core.html.html_tag_scanner'

local BLANK = ' '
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
    visible_text = visible_text:sub(1, tag.start_col)
      .. BLANK:rep(tag.end_col - tag.start_col)
      .. visible_text:sub(tag.end_col + 1)
  end
  if not picture_tag or vim.trim(visible_text) ~= '' then return nil end
  local attributes = picture_tag.attributes
  return {
    src = html_picture_source.collect(tags)[picture_tag] or attributes.src,
    width = attributes.width,
    height = attributes.height,
  }
end

---@param cell_text string
---@return PictureRequestProps?
function table_cell_picture.parse(cell_text)
  return parse_markdown(cell_text) or parse_html(cell_text)
end

return table_cell_picture
