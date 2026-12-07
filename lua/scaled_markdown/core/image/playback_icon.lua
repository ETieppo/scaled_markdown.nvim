local RASTER_PATTERN = '^\27P[%d;]*q"%d+;%d+;(%d+);(%d+)()'
local PALETTE = '#254;2;6;7;9#255;2;100;100;100'
local DISK_REGISTER = '$#254'
local GLYPH_REGISTER = '$#255'
local LAST_REGISTER_PATTERN = '.*(#%d+)'
local BAND_END = '-'
local BAND_HEIGHT = 6
local EMPTY_SIXEL = 63
local RUN_FORMAT = '!%d%s'
local MIN_RUN = 4
local SIZE_RATIO = 0.3
local MIN_DIAMETER = 24
local MAX_DIAMETER = 112
local DISK_OPACITY = 0.65
local THRESHOLD_SIZE = 4
---@type integer[][]
local THRESHOLDS = {
  { 0, 8, 2, 10 },
  { 12, 4, 14, 6 },
  { 3, 11, 1, 9 },
  { 15, 7, 13, 5 },
}
local THRESHOLD_COUNT = 16

---@alias PlaybackIcon 'play'|'pause'

---@class IconPlacementProps
---@field left integer
---@field top integer
---@field diameter integer

---@class playback_icon
local playback_icon = {
  ---@type PlaybackIcon
  PLAY = 'play',
  ---@type PlaybackIcon
  PAUSE = 'pause',
}

---@type table<PlaybackIcon, fun(u: number, v: number): boolean>
local IS_GLYPH_BY_ICON = {
  play = function(u, v)
    local half_height = 0.22
    local distance = math.abs(v - 0.5)
    return distance <= half_height
      and u >= 0.38
      and u <= 0.38 + 0.36 * (1 - distance / half_height)
  end,
  pause = function(u, v)
    local distance = math.abs(u - 0.5)
    return math.abs(v - 0.5) <= 0.2 and distance >= 0.05 and distance <= 0.16
  end,
}

---@param width integer
---@param height integer
---@return IconPlacementProps?
local function place(width, height)
  local shortest = math.min(width, height)
  if shortest < MIN_DIAMETER then return nil end
  local diameter = math.floor(shortest * SIZE_RATIO)
  diameter = math.min(MAX_DIAMETER, math.max(MIN_DIAMETER, diameter))
  return {
    left = math.floor((width - diameter) / 2),
    top = math.floor((height - diameter) / 2),
    diameter = diameter,
  }
end

---@param icon PlaybackIcon
---@param opacity number
---@param diameter integer
---@param x integer
---@param y integer
---@return boolean is_disk
---@return boolean is_glyph
local function classify(icon, opacity, diameter, x, y)
  local u, v = (x + 0.5) / diameter, (y + 0.5) / diameter
  local du, dv = u - 0.5, v - 0.5
  if du * du + dv * dv > 0.25 then return false, false end
  local threshold = THRESHOLDS[y % THRESHOLD_SIZE + 1][x % THRESHOLD_SIZE + 1]
    / THRESHOLD_COUNT
  if IS_GLYPH_BY_ICON[icon](u, v) then return false, threshold < opacity end
  return threshold < opacity * DISK_OPACITY, false
end

---@param left integer
---@param values integer[]
---@return string
local function encode_run(left, values)
  ---@type string[]
  local parts = { RUN_FORMAT:format(left, string.char(EMPTY_SIXEL)) }
  local index = 1
  while index <= #values do
    local last = index
    while values[last + 1] == values[index] do
      last = last + 1
    end
    local count = last - index + 1
    local character = string.char(EMPTY_SIXEL + values[index])
    parts[#parts + 1] = count >= MIN_RUN and RUN_FORMAT:format(count, character)
      or character:rep(count)
    index = last + 1
  end
  return table.concat(parts)
end

---@param icon PlaybackIcon
---@param opacity number
---@param placement IconPlacementProps
---@param band integer
---@return string?
local function build_band(icon, opacity, placement, band)
  local diameter = placement.diameter
  local first_y = band * BAND_HEIGHT - placement.top
  if first_y + BAND_HEIGHT <= 0 or first_y >= diameter then return nil end
  ---@type integer[]
  local disk, glyph = {}, {}
  for x = 0, diameter - 1 do
    local disk_bits, glyph_bits = 0, 0
    for row = 0, BAND_HEIGHT - 1 do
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
    .. encode_run(placement.left, disk)
    .. GLYPH_REGISTER
    .. encode_run(placement.left, glyph)
end

---@param payload string
---@param header_end integer
---@param icon PlaybackIcon
---@param opacity number
---@param placement IconPlacementProps
---@return string
local function insert(payload, header_end, icon, opacity, placement)
  ---@type string[]
  local parts = { payload:sub(1, header_end - 1), PALETTE }
  local position = header_end
  local band = 0
  local register = ''
  while true do
    local band_end = payload:find(BAND_END, position, true)
    if not band_end then break end
    local content = payload:sub(position, band_end - 1)
    register = content:match(LAST_REGISTER_PATTERN) or register
    local drawn = build_band(icon, opacity, placement, band)
    parts[#parts + 1] = content
    parts[#parts + 1] = drawn and drawn .. register
    parts[#parts + 1] = BAND_END
    position = band_end + 1
    band = band + 1
  end
  parts[#parts + 1] = payload:sub(position)
  return table.concat(parts)
end

---@param payload string
---@return integer? width
---@return integer? height
---@return integer header_end
local function read_header(payload)
  local width, height, header_end = payload:match(RASTER_PATTERN)
  return tonumber(width), --[[@as integer?]]
    tonumber(height), --[[@as integer?]]
    header_end --[[@as integer]]
end

---@param payload string
---@param icon PlaybackIcon?
---@param opacity number
---@return string
function playback_icon.draw(payload, icon, opacity)
  if not icon then return payload end
  local width, height, header_end = read_header(payload)
  local placement = width and height and place(width, height)
  if not placement then return payload end
  return insert(payload, header_end, icon, opacity, placement)
end

---@param strips string[]?
---@param whole string
---@param icon PlaybackIcon?
---@param opacity number
---@return string[]?
function playback_icon.draw_strips(strips, whole, icon, opacity)
  if not strips or not icon then return strips end
  local width, height = read_header(whole)
  local placement = width and height and place(width, height)
  if not placement then return strips end
  ---@type string[]
  local drawn = {}
  local top = 0
  for index, strip in ipairs(strips) do
    local _, strip_height, header_end = read_header(strip)
    drawn[index] = strip_height
        and insert(strip, header_end, icon, opacity, {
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
