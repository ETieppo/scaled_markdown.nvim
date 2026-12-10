local SIZE_RATIO = 0.3
local MIN_DIAMETER = 24
local MAX_DIAMETER = 112

---@alias PlaybackIcon 'play'|'pause'
---@alias PlaybackIconPart 'disk'|'glyph'

---@class IconPlacementProps
---@field left integer
---@field top integer
---@field diameter integer

---@class playback_icon_shape
local playback_icon_shape = {
  ---@type PlaybackIcon
  PLAY = 'play',
  ---@type PlaybackIcon
  PAUSE = 'pause',
  ---@type PlaybackIconPart
  DISK = 'disk',
  ---@type PlaybackIconPart
  GLYPH = 'glyph',
  DISK_OPACITY = 0.65,
  ---@type integer[]
  DISK_RGB = { 15, 18, 23 },
  ---@type integer[]
  GLYPH_RGB = { 255, 255, 255 },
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
function playback_icon_shape.place(width, height)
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
---@param diameter integer
---@param x integer
---@param y integer
---@return PlaybackIconPart?
function playback_icon_shape.part_at(icon, diameter, x, y)
  local u, v = (x + 0.5) / diameter, (y + 0.5) / diameter
  local du, dv = u - 0.5, v - 0.5
  if du * du + dv * dv > 0.25 then return nil end
  return IS_GLYPH_BY_ICON[icon](u, v) and playback_icon_shape.GLYPH
    or playback_icon_shape.DISK
end

return playback_icon_shape
