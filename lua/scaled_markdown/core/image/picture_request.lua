local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_size = require 'scaled_markdown.core.image.image_size'
local image_source = require 'scaled_markdown.core.image.image_source'

local WINDOW_ROW_MARGIN = 2

---@class PictureRequestProps
---@field src? string
---@field source? ImageSourceProps
---@field width? string
---@field height? string
---@field slice? ImageSliceProps
---@field pan? ImagePanProps
---@field video? MotionProps
---@field enlarge? PictureEnlargeFn
---@field is_drawing? boolean
---@field is_transparent? boolean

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

---@param area SharedTextAreaProps
---@param surrounding_rows? integer
---@return integer
function picture_request.max_rows(area, surrounding_rows)
  return math.max(1, area.height - WINDOW_ROW_MARGIN - (surrounding_rows or 0))
end

---@param buf integer
---@param props PictureRequestProps
---@param picture PlacedPictureProps
---@param max_columns integer
---@param max_rows integer
---@return ImageRequestProps
local function build_request(buf, props, picture, max_columns, max_rows)
  local width_columns = image_size.parse_width(props.width, max_columns)
  return {
    buf = buf,
    source = picture.source,
    max_columns = max_columns,
    max_rows = max_rows,
    width_columns = width_columns,
    height_pixels = not width_columns and image_size.parse_height(props.height)
      or nil,
    slice = props.slice,
    pan = props.pan,
    motion = picture.motion,
    is_drawing = picture.is_drawing,
    is_transparent = props.is_transparent,
  }
end

---@param buf integer
---@param src string?
---@return ImageSourceProps?
function picture_request.watch_source(buf, src)
  image_file_watcher.add(buf, image_source.locate(buf, src))
  return image_source.resolve(buf, src)
end

---@param props PictureRequestProps
---@param source ImageSourceProps
---@return PlacedPictureProps
local function build_picture(props, source)
  return {
    source = source,
    motion = resolve_motion(props, source.path),
    enlarge = props.enlarge,
    is_drawing = props.is_drawing,
  }
end

---@param buf integer
---@param props PictureRequestProps
---@param max_columns integer
---@param max_rows integer
---@return boolean is_ready
function picture_request.prepare(buf, props, max_columns, max_rows)
  local source = props.source
  if not source or not image_service.can_draw(source.path) then return true end
  local picture = build_picture(props, source)
  return image_service.prepare(
    build_request(buf, props, picture, max_columns, max_rows)
  )
end

---@param buf integer
---@param props PictureRequestProps
---@param max_columns integer
---@param max_rows integer
---@return ImageArtProps? art
---@return PlacedPictureProps? picture
---@return boolean? is_pending
function picture_request.load(buf, props, max_columns, max_rows)
  if not image_service.is_available() then return nil end
  local source = props.source or picture_request.watch_source(buf, props.src)
  if not source or not image_service.can_draw(source.path) then return nil end
  local picture = build_picture(props, source)
  local art = image_service.request(
    build_request(buf, props, picture, max_columns, max_rows)
  )
  if art then return art, picture end
  if art == false then return nil, picture end
  local last_art = image_service.last_drawn(source.path, props.slice)
  return last_art, picture, last_art == nil
end

return picture_request
