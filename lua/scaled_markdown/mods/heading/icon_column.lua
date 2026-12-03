local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local ICON_POSITION_ENUM =
  require 'scaled_markdown.mods.heading.icon_position_enum'
local gradient_chunks = require 'scaled_markdown.core.highlight.gradient_chunks'
local renderer_style = require 'scaled_markdown.mods.heading.renderer_style'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

---@class heading_icon_column
local icon_column = {}

---@param head_props HeadProps
---@return integer
function icon_column.measure(head_props)
  local icon = renderer_style.icon(head_props)
  if not icon then return 0 end
  return utf8_text.display_width(icon .. (head_props.icon_gap or ''))
end

---@param head_props HeadProps
---@param line_count integer
---@return integer
function icon_column.row(head_props, line_count)
  if head_props.icon_position == ICON_POSITION_ENUM.TOP then return 1 end
  if head_props.icon_position == ICON_POSITION_ENUM.BOTTOM then
    return line_count
  end
  return math.ceil(line_count / 2)
end

---@param head_props HeadProps
---@param is_icon_row boolean
---@return [string, string][]
function icon_column.build(head_props, is_icon_row)
  local icon = renderer_style.icon(head_props)
  if not icon then return {} end
  if not is_icon_row then
    return {
      {
        string.rep(' ', icon_column.measure(head_props)),
        CORE_CONSTANTS.PADDING_HIGHLIGHT,
      },
    }
  end
  local chunks = gradient_chunks.from_text(icon, nil, head_props)
  if head_props.icon_gap and head_props.icon_gap ~= '' then
    chunks[#chunks + 1] =
      { head_props.icon_gap, CORE_CONSTANTS.PADDING_HIGHLIGHT }
  end
  return chunks
end

return icon_column
