local number_range = require 'scaled_markdown.core.math.number_range'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'

local STEP_COLUMNS = 8
---@type integer[]
local NEARBY_STEPS = { 1, -1, 2, -2 }

---@class PicturePanStateProps
---@field offset integer
---@field max_offset integer

---@class picture_pan
---@field STEP_COLUMNS integer
local picture_pan = { STEP_COLUMNS = STEP_COLUMNS }

---@type table<integer, table<string, PicturePanStateProps>>
local states_by_buffer = {}
---@type (fun())?
local changed_listener = nil

---@param buf integer
---@param path string
---@param max_offset integer
---@return integer offset
function picture_pan.resolve(buf, path, max_offset)
  local states = states_by_buffer[buf] or {}
  states_by_buffer[buf] = states
  local state = states[path] or { offset = 0, max_offset = 0 }
  states[path] = state
  state.max_offset = math.max(0, max_offset)
  state.offset = number_range.clamp(state.offset, 0, state.max_offset)
  return state.offset
end

---@param buf integer
---@param path string
---@return boolean
function picture_pan.can_pan(buf, path)
  local state = (states_by_buffer[buf] or {})[path]
  return state ~= nil and state.max_offset > 0
end

---@param buf integer
---@param path string
---@param steps integer
---@return boolean is_changed
function picture_pan.step(buf, path, steps)
  local state = (states_by_buffer[buf] or {})[path]
  if not state then return false end
  local offset =
    number_range.clamp(state.offset + steps * STEP_COLUMNS, 0, state.max_offset)
  if offset == state.offset then return false end
  state.offset = offset
  if changed_listener then changed_listener() end
  return true
end

---@param buf integer
---@param path string
---@param ratio number
---@param shown_columns integer
---@param max_offset integer
---@return integer offset
function picture_pan.rescale(buf, path, ratio, shown_columns, max_offset)
  local state = (states_by_buffer[buf] or {})[path]
  local center = (state and state.offset or 0) + shown_columns / 2
  local offset = number_rounding.round(center * ratio - shown_columns / 2)
  return number_range.clamp(offset, 0, max_offset)
end

---@param buf integer
---@param path string
---@param offset integer
function picture_pan.set(buf, path, offset)
  local state = (states_by_buffer[buf] or {})[path]
  if state then state.offset = math.max(0, offset) end
end

---@param buf integer
---@param path string
---@return integer[] offsets
function picture_pan.list_nearby(buf, path)
  local state = (states_by_buffer[buf] or {})[path]
  ---@type integer[]
  local offsets = {}
  if not state then return offsets end
  ---@type table<integer, boolean>
  local is_listed = { [state.offset] = true }
  for _, steps in ipairs(NEARBY_STEPS) do
    local offset = number_range.clamp(
      state.offset + steps * STEP_COLUMNS,
      0,
      state.max_offset
    )
    if not is_listed[offset] then
      is_listed[offset] = true
      offsets[#offsets + 1] = offset
    end
  end
  return offsets
end

---@param buf integer
function picture_pan.release(buf) states_by_buffer[buf] = nil end

---@param listener fun()
function picture_pan.set_changed_listener(listener) changed_listener = listener end

return picture_pan
