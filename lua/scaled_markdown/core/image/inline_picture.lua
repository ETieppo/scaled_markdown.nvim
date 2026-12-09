local image_service = require 'scaled_markdown.core.image.image_service'
local picture_request = require 'scaled_markdown.core.image.picture_request'
local png_size = require 'scaled_markdown.core.image.png_size'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

local ONE_ROW = 1
local MAX_HEIGHT_FOR_ONE_ROW = 1.4

---@class inline_picture
local inline_picture = {}

---@param path string
---@return boolean
local function fits_one_row(path)
  local _, height = png_size.read(path)
  if not height then return false end
  return height <= terminal_cell_size.resolve().height * MAX_HEIGHT_FOR_ONE_ROW
end

---@param buf integer
---@param source ImageSourceProps|false|nil
---@param max_columns integer
---@param max_rows? integer
---@return ImageArtProps?
function inline_picture.load(buf, source, max_columns, max_rows)
  if not source or not image_service.is_available() then return nil end
  local rows = fits_one_row(source.path) and ONE_ROW or max_rows
  if not rows then return nil end
  local art = picture_request.load(buf, {
    source = source,
    is_drawing = true,
    is_transparent = true,
  }, max_columns, rows)
  if not art or art.columns > max_columns or art.rows > rows then return nil end
  return art
end

return inline_picture
