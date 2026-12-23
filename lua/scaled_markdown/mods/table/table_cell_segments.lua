---@class table_cell_segments
local table_cell_segments = {}

---@param segments TableCellSegmentProps[]
---@param text string
---@param is_code boolean
---@param highlight? string
---@param styles? string[]
function table_cell_segments.append(segments, text, is_code, highlight, styles)
  if text == '' then return end
  local last_segment = segments[#segments]
  if
    last_segment
    and last_segment.is_code == is_code
    and last_segment.highlight == highlight
    and vim.deep_equal(last_segment.styles, styles)
  then
    last_segment.text = last_segment.text .. text
    return
  end
  segments[#segments + 1] =
    { text = text, is_code = is_code, highlight = highlight, styles = styles }
end

return table_cell_segments
