local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local playback_icon_shape =
  require 'scaled_markdown.core.image.playback_icon_shape'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

local CURSOR_DOWN_FORMAT = '\27[%dB'
local CURSOR_RIGHT_FORMAT = '\27[%dC'
local MAX_ALPHA = 255
local CLEAR_PIXEL = '\0\0\0\0'
local DISK_RGB = '\15\18\23'
local GLYPH_RGB = '\255\255\255'

---@class playback_icon_overlay
local playback_icon_overlay = {}

---@param format string
---@param count integer
---@return string
local function move(format, count)
  return count > 0 and format:format(count) or ''
end

---@param rgb string
---@param opacity number
---@return string
local function build_pixel(rgb, opacity)
  return rgb .. string.char(math.floor(opacity * MAX_ALPHA + 0.5))
end

---@param icon PlaybackIcon
---@param opacity number
---@param diameter integer
---@param left integer
---@param top integer
---@return string
local function draw_pixels(icon, opacity, diameter, left, top)
  ---@type table<PlaybackIconPart, string>
  local pixel_by_part = {
    disk = build_pixel(DISK_RGB, opacity * playback_icon_shape.DISK_OPACITY),
    glyph = build_pixel(GLYPH_RGB, opacity),
  }
  ---@type string[]
  local pixels = { CLEAR_PIXEL:rep((left + diameter) * top) }
  for y = 0, diameter - 1 do
    pixels[#pixels + 1] = CLEAR_PIXEL:rep(left)
    for x = 0, diameter - 1 do
      local part = playback_icon_shape.part_at(icon, diameter, x, y)
      pixels[#pixels + 1] = part and pixel_by_part[part] or CLEAR_PIXEL
    end
  end
  return table.concat(pixels)
end

---@param icon PlaybackIcon
---@param opacity number
---@param placement IconPlacementProps
---@return string
function playback_icon_overlay.build(icon, opacity, placement)
  local cell_size = terminal_cell_size.resolve()
  local left = placement.left % cell_size.width
  local top = placement.top % cell_size.height
  local diameter = placement.diameter
  return move(CURSOR_DOWN_FORMAT, math.floor(placement.top / cell_size.height))
    .. move(CURSOR_RIGHT_FORMAT, math.floor(placement.left / cell_size.width))
    .. kitty_graphics_protocol.build_overlay(
      draw_pixels(icon, opacity, diameter, left, top),
      left + diameter,
      top + diameter
    )
end

return playback_icon_overlay
