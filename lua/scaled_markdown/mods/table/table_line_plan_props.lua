---@meta

---@alias TableVirtualChunkProps [string, string|string[]]

---@alias TableVirtualLineProps TableVirtualChunkProps[]

---@class TableRowEntryProps
---@field row integer
---@field lines TableVirtualLineProps[]
---@field is_wide boolean
---@field is_revealed boolean

---@class TableAnchorProps
---@field row integer
---@field overlay_line? TableVirtualLineProps
---@field lines_above TableVirtualLineProps[]
---@field lines_below TableVirtualLineProps[]

---@class TableLinePlanProps
---@field anchors TableAnchorProps[]
---@field concealed_rows integer[]
