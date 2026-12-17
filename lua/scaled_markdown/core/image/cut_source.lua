local IMAGE_READER_ENUM = require 'scaled_markdown.core.enums.image_reader_enum'
local cache_key = require 'scaled_markdown.core.cache.cache_key'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local png_size = require 'scaled_markdown.core.image.png_size'
local sized_copy = require 'scaled_markdown.core.image.sized_copy'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

local COPY_COMPRESSION = 'png:compression-level=1'
local PALETTE_WRITER = 'png8'
local MUCH_LARGER = 2
local DRAWING_KEY = 'drawing'
local PHOTO_KEY = ''
---@type string[]
local SHARED_PALETTE = {
  '(',
  '+clone',
  '-sample',
  '1024x1024>',
  '+dither',
  '-colors',
  '256',
  '-unique-colors',
  '-write',
  'mpr:palette',
  '+delete',
  ')',
  '+dither',
  '-remap',
  'mpr:palette',
}

---@class cut_source
local cut_source = {}

---@param box ImageBoxProps
---@return boolean
function cut_source.is_cut(box) return (box.slice_top or box.pan_left) ~= nil end

---@param source ImageSourceProps
---@param box ImageBoxProps
---@return boolean
function cut_source.is_worth_a_copy(source, box)
  if cut_source.is_cut(box) then return true end
  if source.reader ~= IMAGE_READER_ENUM.PNG then return false end
  local width = png_size.read(source.path)
  return width ~= nil and width >= box.width * MUCH_LARGER
end

---@param source ImageSourceProps
---@param box ImageBoxProps
---@param background string
---@return string
local function whole_key(source, box, background)
  return cache_key.join {
    source.path,
    source.version,
    magick_source.resolve_geometry(box),
    background,
    box.is_drawing and DRAWING_KEY or PHOTO_KEY,
    tostring(box.is_transparent),
  }
end

---@param command string[]
---@param box ImageBoxProps
---@param path string
---@return string[]
local function write_copy(command, box, path)
  local writer = box.is_drawing and PALETTE_WRITER or IMAGE_READER_ENUM.PNG
  vim.list_extend(
    command,
    { '-define', COPY_COMPRESSION, writer .. ':' .. path }
  )
  return command
end

---@param source ImageSourceProps
---@param path string
---@return ImageSourceProps
local function copy_of(source, path)
  return {
    path = path,
    reader = IMAGE_READER_ENUM.PNG,
    version = source.version,
  }
end

---@param box ImageBoxProps
---@param slice_top integer?
---@return ImageBoxProps
local function sized_box(box, slice_top)
  local sized = vim.deepcopy(box)
  sized.is_sized = true
  sized.slice_top = slice_top
  return sized
end

---@param box ImageBoxProps
---@return integer? top
---@return integer height
local function measure_band(box)
  local top = box.slice_top or 0
  local roam_height = box.roam_height
  if not roam_height then return top, box.height end
  local step = math.max(1, math.floor(roam_height / 2))
  local band_top = math.floor(top / step) * step
  local band_height = roam_height + step
  if top + box.height > band_top + band_height then return nil, 0 end
  return band_top, band_height
end

---@param whole ImageSourceProps
---@param box ImageBoxProps
---@param top integer
---@param height integer
---@param path string
---@return string[]
local function build_band_command(whole, box, top, height, path)
  local command = magick_source.start_command()
  vim.list_extend(command, {
    whole.reader .. ':' .. whole.path,
    '-crop',
    ('0x%d+0+%d'):format(height, top),
    '+repage',
  })
  return write_copy(command, box, path)
end

---@class CutBandProps
---@field whole ImageSourceProps
---@field whole_key string
---@field box ImageBoxProps
---@field is_ahead boolean

---@param band CutBandProps
---@param on_ready fun(source: ImageSourceProps, box: ImageBoxProps)
local function resolve_band(band, on_ready)
  local whole, box = band.whole, band.box
  local top, height = measure_band(box)
  local function read_whole() on_ready(whole, sized_box(box, box.slice_top)) end
  if not top then return read_whole() end
  local key = cache_key.join { band.whole_key, top, height }
  local is_urgent = box.roam_height ~= nil and not band.is_ahead
  local waits = not is_urgent or sized_copy.find(key) ~= nil
  sized_copy.request(
    key,
    function(path) return build_band_command(whole, box, top, height, path) end,
    function(path)
      if not waits then return end
      if not path then return read_whole() end
      on_ready(copy_of(whole, path), sized_box(box, box.slice_top - top))
    end
  )
  if not waits then read_whole() end
end

---@param box ImageBoxProps
---@return boolean
local function has_band(box)
  return box.slice_top ~= nil
    and (box.pan_left ~= nil or box.roam_height ~= nil)
end

---@param source ImageSourceProps
---@param box ImageBoxProps
---@param on_ready fun(source: ImageSourceProps, box: ImageBoxProps)
---@param is_ahead? boolean
function cut_source.resolve(source, box, on_ready, is_ahead)
  local background = terminal_image_background.resolve()
  local key = whole_key(source, box, background)
  sized_copy.request(key, function(path)
    local command = magick_source.read_at_shown_size(source, box, background)
    if box.is_drawing then vim.list_extend(command, SHARED_PALETTE) end
    return write_copy(command, box, path)
  end, function(path)
    if not path then return on_ready(source, box) end
    local whole = copy_of(source, path)
    if not has_band(box) then
      return on_ready(whole, sized_box(box, box.slice_top))
    end
    resolve_band({
      whole = whole,
      whole_key = key,
      box = box,
      is_ahead = is_ahead == true,
    }, on_ready)
  end)
end

return cut_source
