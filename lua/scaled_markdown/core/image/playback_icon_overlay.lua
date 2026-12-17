local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local playback_icon_shape =
  require 'scaled_markdown.core.image.playback_icon_shape'
local rgba_pixel = require 'scaled_markdown.core.raster.rgba_pixel'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'
local terminal_escape = require 'scaled_markdown.core.terminal.terminal_escape'

---@class playback_icon_overlay
local playback_icon_overlay = {}

---@param rgb integer[]
---@param opacity number
---@return string
local function build_pixel(rgb, opacity)
  return rgba_pixel.encode(rgb, rgba_pixel.alpha(opacity))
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
    disk = build_pixel(
      playback_icon_shape.DISK_RGB,
      opacity * playback_icon_shape.DISK_OPACITY
    ),
    glyph = build_pixel(playback_icon_shape.GLYPH_RGB, opacity),
  }
  ---@type string[]
  local pixels = { rgba_pixel.TRANSPARENT:rep((left + diameter) * top) }
  for y = 0, diameter - 1 do
    pixels[#pixels + 1] = rgba_pixel.TRANSPARENT:rep(left)
    for x = 0, diameter - 1 do
      local part = playback_icon_shape.part_at(icon, diameter, x, y)
      pixels[#pixels + 1] = part and pixel_by_part[part]
        or rgba_pixel.TRANSPARENT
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
  return terminal_escape.move_cursor_down(
    math.floor(placement.top / cell_size.height)
  ) .. terminal_escape.move_cursor_right(
    math.floor(placement.left / cell_size.width)
  ) .. kitty_graphics_protocol.build_overlay(
    draw_pixels(icon, opacity, diameter, left, top),
    left + diameter,
    top + diameter
  )
end

---@param icon PlaybackIcon
---@param opacity number
---@param placement IconPlacementProps
---@param image_id integer
---@return string
function playback_icon_overlay.build_on_frame(
  icon,
  opacity,
  placement,
  image_id
)
  local diameter = placement.diameter
  return kitty_frame.build_overlay(
    image_id,
    draw_pixels(icon, opacity, diameter, 0, 0),
    {
      left = placement.left,
      top = placement.top,
      width = diameter,
      height = diameter,
    }
  )
end

return playback_icon_overlay
