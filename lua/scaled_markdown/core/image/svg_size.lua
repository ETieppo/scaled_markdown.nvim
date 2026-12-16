local html_tag_parser = require 'scaled_markdown.core.html.html_tag_parser'

local ROOT_TAG_PATTERN = '<svg[%s>].-[^?%-]>'
local LENGTH_PATTERN = '^%s*(%d*%.?%d+)%s*(%a*)%s*$'
local VIEW_BOX_PATTERN =
  '^%s*[%d%.%-]+[%s,]+[%d%.%-]+[%s,]+(%d*%.?%d+)[%s,]+(%d*%.?%d+)%s*$'
local VIEW_BOX_ATTRIBUTE = 'viewbox'
---@type table<string, number>
local PIXELS_BY_UNIT = {
  [''] = 1,
  px = 1,
  pt = 96 / 72,
  pc = 16,
  ['in'] = 96,
  cm = 96 / 2.54,
  mm = 96 / 25.4,
}

---@class svg_size
local svg_size = {}

---@param value string?
---@return number?
local function parse_length(value)
  local amount, unit = (value or ''):match(LENGTH_PATTERN)
  local pixels = unit and PIXELS_BY_UNIT[unit:lower()]
  return pixels and tonumber(amount) * pixels or nil
end

---@param header string
---@return number? width
---@return number? height
function svg_size.read(header)
  local root_tag = header:match(ROOT_TAG_PATTERN)
  if not root_tag then return nil end
  local attributes =
    html_tag_parser.parse(root_tag, 0, 0, 0, #root_tag).attributes
  local width = parse_length(attributes.width)
  local height = parse_length(attributes.height)
  if width and height then return width, height end
  local box_width, box_height = (attributes[VIEW_BOX_ATTRIBUTE] or ''):match(
    VIEW_BOX_PATTERN
  )
  if not box_width then return nil end
  local ratio = tonumber(box_height) / tonumber(box_width)
  if width then return width, width * ratio end
  if height then return height / ratio, height end
  return tonumber(box_width), tonumber(box_height)
end

return svg_size
