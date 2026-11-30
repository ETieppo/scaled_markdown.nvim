local HTML_TAG_KIND_ENUM =
  require 'scaled_markdown.core.enums.html_tag_kind_enum'

local COMMENT_PATTERN = '^<!%-%-'
local CLOSING_PATTERN = '^</%s*(%a[%w:%-]*)'
local OPENING_PATTERN = '^<(%a[%w:%-]*)(.-)(/?)%s*>$'
local SELF_CLOSING_MARKER = '/'
---@type string[]
local VALUED_ATTRIBUTE_PATTERNS = {
  '^%s*([%w_:%.%-]+)%s*=%s*"([^"]*)"()',
  "^%s*([%w_:%.%-]+)%s*=%s*'([^']*)'()",
  '^%s*([%w_:%.%-]+)%s*=%s*([^%s"\'=<>`]+)()',
}
local BARE_ATTRIBUTE_PATTERN = '^%s*([%w_:%.%-]+)()'
---@type table<string, boolean>
local VOID_ELEMENTS = {
  area = true,
  base = true,
  br = true,
  col = true,
  embed = true,
  hr = true,
  img = true,
  input = true,
  link = true,
  meta = true,
  source = true,
  track = true,
  wbr = true,
}

---@class html_tag_parser
local html_tag_parser = {}

---@param text string
---@param position integer
---@return string?, string?, integer?
local function match_attribute(text, position)
  for _, pattern in ipairs(VALUED_ATTRIBUTE_PATTERNS) do
    local name, value, next_position = text:match(pattern, position)
    if name then return name, value, next_position end
  end
  local name, next_position = text:match(BARE_ATTRIBUTE_PATTERN, position)
  if name then return name, '', next_position end
  return nil, nil, nil
end

---@param text string
---@return table<string, string>
local function parse_attributes(text)
  ---@type table<string, string>
  local attributes = {}
  local position = 1
  while position <= #text do
    local name, value, next_position = match_attribute(text, position)
    if not name or not value or not next_position then break end
    attributes[name:lower()] = value
    position = next_position
  end
  return attributes
end

---@param text string
---@return HtmlTagKindEnum, string?, table<string, string>
local function classify(text)
  if text:match(COMMENT_PATTERN) then
    return HTML_TAG_KIND_ENUM.COMMENT, nil, {}
  end
  local closing_name = text:match(CLOSING_PATTERN)
  if closing_name then
    return HTML_TAG_KIND_ENUM.CLOSING, closing_name:lower(), {}
  end
  local name, attribute_text, self_closing_marker = text:match(OPENING_PATTERN)
  if not name then return HTML_TAG_KIND_ENUM.OTHER, nil, {} end
  local lower_name = name:lower()
  local is_self_closing = self_closing_marker == SELF_CLOSING_MARKER
    or VOID_ELEMENTS[lower_name] == true
  return is_self_closing and HTML_TAG_KIND_ENUM.SELF_CLOSING
    or HTML_TAG_KIND_ENUM.OPENING,
    lower_name,
    parse_attributes(attribute_text)
end

---@param text string
---@param start_row integer
---@param start_col integer
---@param end_row integer
---@param end_col integer
---@return HtmlTagProps
function html_tag_parser.parse(text, start_row, start_col, end_row, end_col)
  local kind, name, attributes = classify(text)
  return {
    kind = kind,
    name = name,
    attributes = attributes,
    start_row = start_row,
    start_col = start_col,
    end_row = end_row,
    end_col = end_col,
  }
end

return html_tag_parser
