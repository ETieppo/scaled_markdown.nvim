local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_size = require 'scaled_markdown.core.image.image_size'
local image_source = require 'scaled_markdown.core.image.image_source'

---@class PictureRequestProps
---@field src? string
---@field width? string
---@field height? string

---@class picture_request
local picture_request = {}

---@param buf integer
---@param props PictureRequestProps
---@param max_columns integer
---@param max_rows integer
---@return ImageArtProps? art
---@return PlacedPictureProps? picture
function picture_request.load(buf, props, max_columns, max_rows)
  image_file_watcher.add(buf, image_source.locate(buf, props.src))
  local source = image_source.resolve(buf, props.src)
  if not source then return nil end
  ---@type PlacedPictureProps
  local picture = { source = source }
  local width_columns = image_size.parse_width(props.width, max_columns)
  local art = image_service.request {
    buf = buf,
    source = source,
    max_columns = max_columns,
    max_rows = max_rows,
    width_columns = width_columns,
    height_pixels = not width_columns and image_size.parse_height(props.height)
      or nil,
  }
  if art == nil then return image_service.last_drawn(source.path), picture end
  return art or nil, picture
end

return picture_request
