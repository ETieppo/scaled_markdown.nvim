---@class FrameSplitterProps
---@field push fun(data: string): string[]

---@class frame_splitter
local frame_splitter = {}

---@param end_marker string
---@return FrameSplitterProps
function frame_splitter.new(end_marker)
  local held_bytes = #end_marker - 1
  ---@type string[]
  local parts = {}
  local held = ''

  ---@type FrameSplitterProps
  return {
    push = function(data)
      ---@type string[]
      local frames = {}
      local unread = held .. data
      local position = 1
      local _, marker_end = unread:find(end_marker, position, true)
      while marker_end do
        parts[#parts + 1] = unread:sub(position, marker_end)
        frames[#frames + 1] = table.concat(parts)
        parts = {}
        position = marker_end + 1
        _, marker_end = unread:find(end_marker, position, true)
      end
      local held_start = math.max(position, #unread - held_bytes + 1)
      parts[#parts + 1] = unread:sub(position, held_start - 1)
      held = unread:sub(held_start)
      return frames
    end,
  }
end

return frame_splitter
