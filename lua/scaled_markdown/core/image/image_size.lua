local cache_key = require 'scaled_markdown.core.cache.cache_key'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local CSS_PIXELS_PER_COLUMN = 10
local CSS_PIXELS_PATTERN = '^%s*(%d+%.?%d*)%s*p?x?%s*$'
local PERCENT_PATTERN = '^%s*(%d+%.?%d*)%s*%%%s*$'
local MOTION_KEY_FORMAT = '%s/%s/%s'
local NO_MOTION_KEY = ''

---@class ImageBoxProps
---@field source_key string
---@field is_filled boolean
---@field width integer
---@field height integer

---@class image_size
local image_size = {}

---@param value string?
---@param max_columns integer
---@return integer?
function image_size.parse_width(value, max_columns)
  if not value then return nil end
  local percent = value:match(PERCENT_PATTERN)
  if percent then
    return math.max(1, math.floor(max_columns * tonumber(percent) / 100))
  end
  local pixels = value:match(CSS_PIXELS_PATTERN)
  if not pixels then return nil end
  return math.max(
    1,
    number_rounding.round(tonumber(pixels) / CSS_PIXELS_PER_COLUMN)
  )
end

---@param value string?
---@return number?
function image_size.parse_height(value)
  local pixels = tonumber((value or ''):match(CSS_PIXELS_PATTERN))
  return pixels and pixels > 0 and pixels or nil
end

---@param request ImageRequestProps
---@param cell_size CellSizeProps
---@return integer
local function resolve_height(request, cell_size)
  local max_height = request.max_rows * cell_size.height
  if not request.height_pixels then return max_height end
  local height = request.height_pixels * cell_size.width / CSS_PIXELS_PER_COLUMN
  return math.min(max_height, math.max(1, number_rounding.round(height)))
end

---@param motion MotionProps?
---@return string
local function motion_key(motion)
  if not motion then return NO_MOTION_KEY end
  return MOTION_KEY_FORMAT:format(
    motion.loop,
    motion.autoplay,
    motion.is_fullscreen == true
  )
end

---@param request ImageRequestProps
---@param cell_size CellSizeProps
---@return ImageBoxProps
function image_size.resolve_box(request, cell_size)
  local columns =
    math.min(request.width_columns or math.huge, request.max_columns)
  local is_filled = (request.width_columns or request.height_pixels) ~= nil
  return {
    source_key = cache_key.join {
      request.source.path,
      request.source.version,
      tostring(is_filled),
      motion_key(request.motion),
      cell_size.width,
      cell_size.height,
      terminal_image_background.resolve(),
    },
    is_filled = is_filled,
    width = columns * cell_size.width,
    height = resolve_height(request, cell_size),
  }
end

---@param box ImageBoxProps
---@return string
function image_size.build_key(box)
  return cache_key.join { box.source_key, box.width, box.height }
end

---@param art ImageArtProps
---@param box ImageBoxProps
---@return boolean
function image_size.fits(art, box)
  local drawn_box = art.box
  if not drawn_box or drawn_box.source_key ~= box.source_key then
    return false
  end
  if art.width > box.width or art.height > box.height then return false end
  local fills_width = art.width == drawn_box.width
  local fills_height = art.height == drawn_box.height
  if not fills_width and not fills_height then return not box.is_filled end
  return (not fills_width or box.width == drawn_box.width)
    and (not fills_height or box.height == drawn_box.height)
end

return image_size
