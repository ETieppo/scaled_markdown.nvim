local READ_AHEAD_CHUNKS = 2

---@class FrameChunkProps
---@field frames string[]
---@field delays_ms integer[]
---@field start_ms? number
---@field frame_ms? number

---@class FramePositionProps
---@field chunk integer
---@field frame integer

---@class FrameWindowProps
---@field put fun(index: integer, chunk: FrameChunkProps)
---@field finish fun(last_index: integer)
---@field has fun(index: integer): boolean
---@field read fun(position: FramePositionProps): string, integer
---@field find_next fun(position: FramePositionProps): FramePositionProps?
---@field is_end fun(position: FramePositionProps): boolean
---@field span_ms fun(position: FramePositionProps): number?, number?
---@field list_upcoming fun(index: integer): integer[]
---@field evict fun(index: integer): integer?
---@field byte_count fun(): integer

---@class frame_window
local frame_window = {}

---@param frames string[]
---@return integer
function frame_window.count_bytes(frames)
  local byte_count = 0
  for _, frame in ipairs(frames) do
    byte_count = byte_count + #frame
  end
  return byte_count
end

---@param is_looping boolean
---@return FrameWindowProps
function frame_window.new(is_looping)
  ---@type table<integer, FrameChunkProps>
  local chunks = {}
  ---@type integer?
  local chunk_count = nil
  local byte_count = 0

  ---@param index integer
  ---@return integer?
  local function index_after(index)
    if not chunk_count or index < chunk_count then return index + 1 end
    return is_looping and 1 or nil
  end

  ---@param index integer
  ---@return integer[]
  local function list_upcoming(index)
    local indexes = { index }
    for _ = 1, READ_AHEAD_CHUNKS do
      local following = index_after(indexes[#indexes])
      if not following or following == index then break end
      indexes[#indexes + 1] = following
    end
    return indexes
  end

  ---@param index integer
  ---@return integer?
  local function find_needed_last(index)
    local upcoming = list_upcoming(index)
    ---@type integer?
    local played = nil
    ---@type integer?
    local ahead = nil
    for candidate in pairs(chunks) do
      if not vim.tbl_contains(upcoming, candidate) then
        if candidate < index then
          played = math.max(played or candidate, candidate)
        else
          ahead = math.max(ahead or candidate, candidate)
        end
      end
    end
    return played or ahead
  end

  ---@type FrameWindowProps
  return {
    put = function(index, chunk)
      chunks[index] = chunk
      byte_count = byte_count + frame_window.count_bytes(chunk.frames)
    end,

    finish = function(last_index)
      chunk_count = math.min(chunk_count or last_index, last_index)
    end,

    has = function(index) return chunks[index] ~= nil end,

    read = function(position)
      local chunk = chunks[position.chunk]
      return chunk.frames[position.frame], chunk.delays_ms[position.frame]
    end,

    find_next = function(position)
      local chunk = chunks[position.chunk]
      if not chunk then return nil end
      if position.frame < #chunk.frames then
        return { chunk = position.chunk, frame = position.frame + 1 }
      end
      local following = index_after(position.chunk)
      if not following or not chunks[following] then return nil end
      return { chunk = following, frame = 1 }
    end,

    is_end = function(position)
      local chunk = chunks[position.chunk]
      return not is_looping
        and chunk ~= nil
        and position.chunk == chunk_count
        and position.frame == #chunk.frames
    end,

    span_ms = function(position)
      local chunk = chunks[position.chunk]
      if not chunk or not chunk.start_ms or not chunk.frame_ms then
        return nil
      end
      local end_ms = chunk.start_ms + position.frame * chunk.frame_ms
      return math.max(chunk.start_ms, end_ms - chunk.frame_ms), end_ms
    end,

    list_upcoming = list_upcoming,

    evict = function(index)
      local evicted = find_needed_last(index)
      if not evicted then return nil end
      local freed_bytes = frame_window.count_bytes(chunks[evicted].frames)
      chunks[evicted] = nil
      byte_count = byte_count - freed_bytes
      return freed_bytes
    end,

    byte_count = function() return byte_count end,
  }
end

return frame_window
