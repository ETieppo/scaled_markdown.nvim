local iterm_image = require 'scaled_markdown.core.terminal.iterm_image'
local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local playback_icon_overlay =
  require 'scaled_markdown.core.image.playback_icon_overlay'
local playback_icon_shape =
  require 'scaled_markdown.core.image.playback_icon_shape'
local sixel_band_writer =
  require 'scaled_markdown.core.terminal.sixel_band_writer'
local sixel_encoder = require 'scaled_markdown.core.terminal.sixel_encoder'
local sixel_header = require 'scaled_markdown.core.terminal.sixel_header'

local FRAME_COLORS = 254
local DISK_COLOR = FRAME_COLORS
local GLYPH_COLOR = FRAME_COLORS + 1
local PALETTE = sixel_encoder.define_color(
  DISK_COLOR,
  playback_icon_shape.DISK_RGB
) .. sixel_encoder.define_color(GLYPH_COLOR, playback_icon_shape.GLYPH_RGB)
local DISK_REGISTER = sixel_band_writer.CARRIAGE_RETURN
  .. sixel_encoder.select_color(DISK_COLOR)
local GLYPH_REGISTER = sixel_band_writer.CARRIAGE_RETURN
  .. sixel_encoder.select_color(GLYPH_COLOR)
local LAST_REGISTER_PATTERN = '.*('
  .. vim.pesc(sixel_band_writer.COLOR_INTRODUCER)
  .. '%d+)'
local BAND_HEIGHT = sixel_band_writer.BAND_HEIGHT
local THRESHOLD_SIZE = 4
---@type integer[][]
local THRESHOLDS = {
  { 0, 8, 2, 10 },
  { 12, 4, 14, 6 },
  { 3, 11, 1, 9 },
  { 15, 7, 13, 5 },
}
local THRESHOLD_COUNT = 16

---@class playback_icon
local playback_icon = {
  PLAY = playback_icon_shape.PLAY,
  PAUSE = playback_icon_shape.PAUSE,
  FRAME_COLORS = FRAME_COLORS,
}

---@param icon PlaybackIcon
---@param opacity number
---@param diameter integer
---@param x integer
---@param y integer
---@return boolean is_disk
---@return boolean is_glyph
local function classify(icon, opacity, diameter, x, y)
  local part = playback_icon_shape.part_at(icon, diameter, x, y)
  if not part then return false, false end
  local threshold = THRESHOLDS[y % THRESHOLD_SIZE + 1][x % THRESHOLD_SIZE + 1]
    / THRESHOLD_COUNT
  if part == playback_icon_shape.GLYPH then
    return false, threshold < opacity
  end
  return threshold < opacity * playback_icon_shape.DISK_OPACITY, false
end

---@param icon PlaybackIcon
---@param opacity number
---@param placement IconPlacementProps
---@param band integer
---@param height integer
---@return string?
local function build_band(icon, opacity, placement, band, height)
  local diameter = placement.diameter
  local row_count = math.min(BAND_HEIGHT, height - band * BAND_HEIGHT)
  local first_y = band * BAND_HEIGHT - placement.top
  if first_y + BAND_HEIGHT <= 0 or first_y >= diameter then return nil end
  ---@type integer[]
  local disk, glyph = {}, {}
  for x = 0, diameter - 1 do
    local disk_bits, glyph_bits = 0, 0
    for row = 0, row_count - 1 do
      local y = first_y + row
      if y >= 0 and y < diameter then
        local is_disk, is_glyph = classify(icon, opacity, diameter, x, y)
        if is_disk then disk_bits = disk_bits + 2 ^ row end
        if is_glyph then glyph_bits = glyph_bits + 2 ^ row end
      end
    end
    disk[x + 1], glyph[x + 1] = disk_bits, glyph_bits
  end
  return DISK_REGISTER
    .. sixel_band_writer.encode_row(placement.left, disk)
    .. GLYPH_REGISTER
    .. sixel_band_writer.encode_row(placement.left, glyph)
end

---@param payload string
---@param header_end integer
---@param height integer
---@param icon PlaybackIcon
---@param opacity number
---@param placement IconPlacementProps
---@return string
local function insert(payload, header_end, height, icon, opacity, placement)
  ---@type string[]
  local parts = { payload:sub(1, header_end - 1), PALETTE }
  local position = header_end
  local band = 0
  local register = ''
  while true do
    local band_end = payload:find(sixel_band_writer.NEXT_BAND, position, true)
    if not band_end then break end
    local content = payload:sub(position, band_end - 1)
    register = content:match(LAST_REGISTER_PATTERN) or register
    local drawn = build_band(icon, opacity, placement, band, height)
    parts[#parts + 1] = content
    parts[#parts + 1] = drawn and drawn .. register
    parts[#parts + 1] = sixel_band_writer.NEXT_BAND
    position = band_end + 1
    band = band + 1
  end
  parts[#parts + 1] = payload:sub(position)
  return table.concat(parts)
end

---@param payload string
---@return IconPlacementProps?
local function place(payload)
  local width, height = sixel_header.read(payload)
  if not width then
    width, height = iterm_image.read_size(payload)
  end
  if not width then
    width, height = select(2, kitty_frame.read(payload))
  end
  if not width or not height then return nil end
  return playback_icon_shape.place(width, height)
end

---@param payload string
---@param icon PlaybackIcon?
---@param opacity number
---@return string
function playback_icon.draw(payload, icon, opacity)
  if not icon then return payload end
  local placement = place(payload)
  if not placement then return payload end
  local _, height, header_end = sixel_header.read(payload)
  if height and header_end then
    return insert(payload, header_end, height, icon, opacity, placement)
  end
  local image_id = kitty_frame.read(payload)
  if not image_id then
    return payload .. playback_icon_overlay.build(icon, opacity, placement)
  end
  return payload
    .. playback_icon_overlay.build_on_frame(icon, opacity, placement, image_id)
end

---@param strips string[]?
---@param whole string
---@param icon PlaybackIcon?
---@param opacity number
---@return string[]?
function playback_icon.draw_strips(strips, whole, icon, opacity)
  if not strips or not icon then return strips end
  local placement = place(whole)
  if not placement then return strips end
  ---@type string[]
  local drawn = {}
  local top = 0
  for index, strip in ipairs(strips) do
    local _, strip_height, header_end = sixel_header.read(strip)
    drawn[index] = strip_height
        and header_end
        and insert(strip, header_end, strip_height, icon, opacity, {
          left = placement.left,
          top = placement.top - top,
          diameter = placement.diameter,
        })
      or strip
    top = top + (strip_height or 0)
  end
  return drawn
end

return playback_icon
