local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_size = require 'scaled_markdown.core.image.image_size'
local image_source = require 'scaled_markdown.core.image.image_source'

local WINDOW_ROW_MARGIN = 2

---@class PictureRequestProps
---@field src? string
---@field width? string
---@field height? string
---@field video? MotionProps

---@class picture_request
local picture_request = {}

---@param props PictureRequestProps
---@param path string
---@return MotionProps?
local function resolve_motion(props, path)
  if props.video then return props.video end
  if image_source.is_video(path) then
    return { autoplay = false, loop = false }
  end
  if image_source.is_animated(path) then
    return { autoplay = true, loop = true }
  end
  return nil
end

---@param buf integer
---@param props PictureRequestProps
---@param area SharedTextAreaProps
---@param max_columns integer
---@param surrounding_rows? integer
---@return ImageArtProps? art
---@return PlacedPictureProps? picture
function picture_request.load(buf, props, area, max_columns, surrounding_rows)
  if not image_service.is_available() then return nil end
  image_file_watcher.add(buf, image_source.locate(buf, props.src))
  local source = image_source.resolve(buf, props.src)
  if not source or not image_service.can_draw(source.path) then return nil end
  ---@type PlacedPictureProps
  local picture =
    { source = source, motion = resolve_motion(props, source.path) }
  local width_columns = image_size.parse_width(props.width, max_columns)
  local art = image_service.request {
    buf = buf,
    source = source,
    max_columns = max_columns,
    max_rows = math.max(
      1,
      area.height - WINDOW_ROW_MARGIN - (surrounding_rows or 0)
    ),
    width_columns = width_columns,
    height_pixels = not width_columns and image_size.parse_height(props.height)
      or nil,
    motion = picture.motion,
  }
  if art then return art, picture end
  if art == false then return nil, picture end
  return image_service.last_drawn(source.path), picture
end

return picture_request
