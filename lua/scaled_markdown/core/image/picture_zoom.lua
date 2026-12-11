local number_rounding = require 'scaled_markdown.core.math.number_rounding'

local OWN_SIZE = 1
local STEP_RATIO = 1.25
local SNAP_RATIO = 1.1
local SMALLEST_FITTED_START = 0.4

---@class PictureZoomStateProps
---@field scale? number
---@field own_columns integer
---@field room_columns integer
---@field starts_fitted boolean
---@field shown_columns? integer

---@class picture_zoom
---@field STEP_RATIO number
---@field NEARBY_STEPS integer[]
local picture_zoom = { STEP_RATIO = STEP_RATIO, NEARBY_STEPS = { 1, -1 } }

---@type table<integer, table<string, PictureZoomStateProps>>
local states_by_buffer = {}
---@type (fun())?
local changed_listener = nil

---@param state PictureZoomStateProps
---@return number
local function fitted_scale(state)
  return math.min(OWN_SIZE, state.room_columns / state.own_columns)
end

---@param state PictureZoomStateProps
---@return number
local function start_scale(state)
  local fitted = fitted_scale(state)
  if state.starts_fitted and fitted >= SMALLEST_FITTED_START then
    return fitted
  end
  return OWN_SIZE
end

---@param state PictureZoomStateProps
---@return number
local function resolve_scale(state)
  local scale = math.min(state.scale or start_scale(state), OWN_SIZE)
  return math.max(fitted_scale(state), scale)
end

---@param state PictureZoomStateProps
---@param scale number
---@return integer
local function count_columns(state, scale)
  if scale >= OWN_SIZE then return state.own_columns end
  if scale <= fitted_scale(state) then return state.room_columns end
  return number_rounding.round(state.own_columns * scale)
end

---@param state PictureZoomStateProps
---@param steps integer
---@return number
local function step_scale(state, steps)
  local fitted = fitted_scale(state)
  local scale = resolve_scale(state) * STEP_RATIO ^ steps
  if scale * SNAP_RATIO >= OWN_SIZE then return OWN_SIZE end
  if scale <= fitted * SNAP_RATIO then return fitted end
  return scale
end

---@param buf integer
---@param path string
---@param own_columns integer
---@param room_columns integer
---@param starts_fitted boolean
---@return integer columns
function picture_zoom.resolve(
  buf,
  path,
  own_columns,
  room_columns,
  starts_fitted
)
  local states = states_by_buffer[buf] or {}
  states_by_buffer[buf] = states
  local state = states[path] or {}
  states[path] = state
  state.own_columns = own_columns
  state.room_columns = room_columns
  state.starts_fitted = starts_fitted
  return count_columns(state, resolve_scale(state))
end

---@param buf integer
---@param path string
---@return boolean
function picture_zoom.can_zoom(buf, path)
  local state = (states_by_buffer[buf] or {})[path]
  return state ~= nil and state.own_columns > state.room_columns
end

---@param buf integer
---@param path string
---@param steps integer
---@return boolean is_changed
function picture_zoom.step(buf, path, steps)
  if not picture_zoom.can_zoom(buf, path) then return false end
  local state = states_by_buffer[buf][path]
  local columns = count_columns(state, resolve_scale(state))
  local scale = step_scale(state, steps)
  if count_columns(state, scale) == columns then return false end
  state.scale = scale
  if changed_listener then changed_listener() end
  return true
end

---@param buf integer
---@param path string
---@param steps integer
---@return integer? columns
function picture_zoom.columns_after(buf, path, steps)
  if not picture_zoom.can_zoom(buf, path) then return nil end
  local state = states_by_buffer[buf][path]
  return count_columns(state, step_scale(state, steps))
end

---@param buf integer
---@param path string
---@return integer? columns
function picture_zoom.shown_columns(buf, path)
  local state = (states_by_buffer[buf] or {})[path]
  return state and state.shown_columns
end

---@param buf integer
---@param path string
---@param columns integer
function picture_zoom.mark_shown(buf, path, columns)
  local state = (states_by_buffer[buf] or {})[path]
  if state then state.shown_columns = columns end
end

---@param buf integer
function picture_zoom.release(buf) states_by_buffer[buf] = nil end

---@param listener fun()
function picture_zoom.set_changed_listener(listener) changed_listener = listener end

return picture_zoom
