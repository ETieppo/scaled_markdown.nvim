local cache_key = require 'scaled_markdown.core.cache.cache_key'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local CSS_PIXELS_PER_COLUMN = 10
local CSS_PIXELS_PATTERN = '^%s*(%d+%.?%d*)%s*p?x?%s*$'
local PERCENT_PATTERN = '^%s*(%d+%.?%d*)%s*%%%s*$'
local MOTION_KEY_FORMAT = '%s/%s/%s'
local NO_MOTION_KEY = ''
local MUTED_KEY_SUFFIX = '/muted'
local SLICE_KEY_FORMAT = '%d+%d'
local NO_SLICE_KEY = ''
local PAN_KEY_FORMAT = '%d/%d'
local NO_PAN_KEY = ''
local STRETCH_KEY_FORMAT = '%dx%d'
local NO_STRETCH_KEY = ''
local FADE_COLUMNS = 4

---@class ImageSliceProps
---@field top_row integer
---@field rows integer

---@class ImagePanProps
---@field left_column integer
---@field full_columns integer

---@class ImageStretchProps
---@field columns integer
---@field rows integer

---@class ImageBoxProps
---@field source_key string
---@field is_filled boolean
---@field width integer
---@field height integer
---@field slice_top? integer
---@field pan_left? integer
---@field full_width? integer
---@field fade_left? integer
---@field fade_right? integer
---@field is_sized? boolean
---@field is_drawing? boolean
---@field is_transparent? boolean
---@field roam_height? integer
---@field stretch_width? integer
---@field stretch_height? integer

---@class image_size
local image_size = {}

---@param value string?
---@param full_length number
---@return number?
local function parse_percent(value, full_length)
  local percent = tonumber((value or ''):match(PERCENT_PATTERN))
  return percent and full_length * percent / 100 or nil
end

---@param value string?
---@param max_columns integer
---@return integer?
function image_size.parse_width(value, max_columns)
  if not value then return nil end
  local columns = parse_percent(value, max_columns)
  if columns then return math.max(1, math.floor(columns)) end
  local pixels = value:match(CSS_PIXELS_PATTERN)
  if not pixels then return nil end
  return number_rounding.round_at_least(
    tonumber(pixels) / CSS_PIXELS_PER_COLUMN,
    1
  )
end

---@param columns integer
---@return string
function image_size.format_width(columns)
  return tostring(columns * CSS_PIXELS_PER_COLUMN)
end

---@param value string?
---@return number?
function image_size.parse_height(value)
  local pixels = tonumber((value or ''):match(CSS_PIXELS_PATTERN))
  return pixels and pixels > 0 and pixels or nil
end

---@param value string?
---@param full_length number
---@return number?
function image_size.parse_length(value, full_length)
  return parse_percent(value, full_length) or image_size.parse_height(value)
end

---@param request ImageRequestProps
---@param cell_size CellSizeProps
---@return integer
local function resolve_height(request, cell_size)
  local max_height = request.max_rows * cell_size.height
  if not request.height_pixels then return max_height end
  local height = request.height_pixels * cell_size.width / CSS_PIXELS_PER_COLUMN
  return math.min(max_height, number_rounding.round_at_least(height, 1))
end

---@param motion MotionProps?
---@return string
local function motion_key(motion)
  if not motion then return NO_MOTION_KEY end
  return MOTION_KEY_FORMAT:format(
    motion.loop,
    motion.autoplay,
    motion.is_fullscreen == true
  ) .. (motion.muted and MUTED_KEY_SUFFIX or '')
end

---@param slice ImageSliceProps?
---@return string
function image_size.slice_key(slice)
  if not slice then return NO_SLICE_KEY end
  return SLICE_KEY_FORMAT:format(slice.top_row, slice.rows)
end

---@param pan ImagePanProps?
---@return string
local function pan_key(pan)
  if not pan then return NO_PAN_KEY end
  return PAN_KEY_FORMAT:format(pan.left_column, pan.full_columns)
end

---@param stretch ImageStretchProps?
---@return string
local function stretch_key(stretch)
  if not stretch then return NO_STRETCH_KEY end
  return STRETCH_KEY_FORMAT:format(stretch.columns, stretch.rows)
end

---@param request ImageRequestProps
---@param cell_size CellSizeProps
---@return ImageBoxProps
function image_size.resolve_box(request, cell_size)
  local columns =
    math.min(request.width_columns or math.huge, request.max_columns)
  local slice = request.slice
  local pan = request.pan
  local is_filled = (request.width_columns or request.height_pixels or slice)
    ~= nil
  local stretch = request.stretch
  local roam_rows = request.roam_rows
  local is_roaming = roam_rows ~= nil
  local fade_width = FADE_COLUMNS * cell_size.width
  local faded_pan = not is_roaming and pan or nil
  local has_more_left = faded_pan ~= nil and faded_pan.left_column > 0
  local has_more_right = faded_pan ~= nil
    and faded_pan.left_column + columns < faded_pan.full_columns
  return {
    source_key = cache_key.join {
      request.source.path,
      request.source.version,
      tostring(is_filled),
      motion_key(request.motion),
      cell_size.width,
      cell_size.height,
      terminal_image_background.resolve(),
      tostring(request.is_transparent),
      image_size.slice_key(slice),
      pan_key(pan),
      tostring(roam_rows),
      stretch_key(stretch),
    },
    is_filled = is_filled,
    width = columns * cell_size.width,
    height = slice and slice.rows * cell_size.height
      or resolve_height(request, cell_size),
    slice_top = slice and slice.top_row * cell_size.height or nil,
    pan_left = pan and pan.left_column * cell_size.width or nil,
    full_width = pan and pan.full_columns * cell_size.width or nil,
    fade_left = has_more_left and fade_width or nil,
    fade_right = has_more_right and fade_width or nil,
    is_drawing = request.is_drawing,
    is_transparent = request.is_transparent,
    roam_height = roam_rows and roam_rows * cell_size.height or nil,
    stretch_width = stretch and stretch.columns * cell_size.width or nil,
    stretch_height = stretch and stretch.rows * cell_size.height or nil,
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
