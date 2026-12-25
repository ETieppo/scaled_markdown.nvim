---@class table_line_planner
local table_line_planner = {}

---@param top_line TableVirtualLineProps
---@param entries TableRowEntryProps[]
---@param bottom_line TableVirtualLineProps
---@param preceding_row? integer
---@param following_row? integer
---@param is_following_row_blank? boolean
---@return TableLinePlanProps?
function table_line_planner.plan(
  top_line,
  entries,
  bottom_line,
  preceding_row,
  following_row,
  is_following_row_blank
)
  ---@type TableLinePlanProps
  local plan = { anchors = {}, concealed_rows = {} }
  ---@type TableVirtualLineProps[]
  local pending_lines = {}
  ---@type TableAnchorProps?
  local open_anchor = nil
  ---@type TableAnchorProps?
  local anchor_before_concealed_rows = nil

  ---@param line TableVirtualLineProps
  local function place(line)
    local target = open_anchor and open_anchor.lines_below or pending_lines
    target[#target + 1] = line
  end

  local function move_lines_past_concealed_rows()
    if not open_anchor then return end
    pending_lines = open_anchor.lines_below
    open_anchor.lines_below = {}
    anchor_before_concealed_rows = open_anchor
    open_anchor = nil
  end

  ---@return boolean
  local function return_lines_before_concealed_rows()
    if not anchor_before_concealed_rows then return false end
    anchor_before_concealed_rows.lines_below = pending_lines
    anchor_before_concealed_rows = nil
    pending_lines = {}
    return true
  end

  place(top_line)
  for _, entry in ipairs(entries) do
    if entry.is_revealed then
      return_lines_before_concealed_rows()
      if not open_anchor and #plan.anchors == 0 and preceding_row then
        plan.anchors[1] = {
          row = preceding_row,
          lines_above = {},
          lines_below = pending_lines,
        }
        pending_lines = {}
      end
      open_anchor = nil
    elseif entry.is_wide then
      plan.concealed_rows[#plan.concealed_rows + 1] = entry.row
      move_lines_past_concealed_rows()
      for _, line in ipairs(entry.lines) do
        place(line)
      end
    else
      open_anchor = {
        row = entry.row,
        overlay_line = entry.lines[1],
        lines_above = pending_lines,
        lines_below = { unpack(entry.lines, 2) },
      }
      anchor_before_concealed_rows = nil
      plan.anchors[#plan.anchors + 1] = open_anchor
      pending_lines = {}
    end
  end
  place(bottom_line)
  if #pending_lines == 0 then return plan end
  if not is_following_row_blank and return_lines_before_concealed_rows() then
    return plan
  end
  if not following_row then return nil end
  plan.anchors[#plan.anchors + 1] = {
    row = following_row,
    lines_above = pending_lines,
    lines_below = {},
  }
  return plan
end

return table_line_planner
