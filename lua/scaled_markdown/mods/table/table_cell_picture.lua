local html_picture_source =
  require 'scaled_markdown.core.html.html_picture_source'
local html_picture_tag = require 'scaled_markdown.core.html.html_picture_tag'
local html_tag_scanner = require 'scaled_markdown.core.html.html_tag_scanner'
local image_link = require 'scaled_markdown.core.parser.image_link'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class table_cell_picture
local table_cell_picture = {}

---@param text string
---@return PictureRequestProps?
local function parse_markdown(text)
  local src = image_link.read_standalone_source(text)
  return src and { src = src }
end

---@param text string
---@return PictureRequestProps?
local function parse_html(text)
  local tags = html_tag_scanner.scan(text, 0, 0)
  local picture_tags = vim.tbl_filter(html_picture_tag.is_picture, tags)
  if
    #picture_tags ~= 1
    or not utf8_text.is_blank(html_picture_tag.blank_out_all(text, tags))
  then
    return nil
  end
  return html_picture_tag.to_request(
    picture_tags[1],
    html_picture_source.collect(tags)
  )
end

---@param cell_text string
---@return PictureRequestProps?
function table_cell_picture.parse(cell_text)
  return parse_markdown(cell_text) or parse_html(cell_text)
end

---@param art ImageArtProps
---@param picture? PlacedPictureProps
---@return TableCellPictureProps
function table_cell_picture.from_art(art, picture)
  return {
    image_id = art.positioned_image_id,
    columns = art.columns,
    rows = art.rows,
    cells = art.lines and art or nil,
    picture = picture,
  }
end

return table_cell_picture
