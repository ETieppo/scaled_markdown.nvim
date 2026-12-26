---@class RenderedOptionProps
---@field original any
---@field applied any

---@class window_option_guard
local window_option_guard = {}

---@type table<integer, WindowOptionsProps>
local saved_options_by_window = {}
---@type table<integer, table<string, RenderedOptionProps>>
local rendered_options_by_buffer = {}

---@param win integer
---@param option_name string
---@return any
local function read(win, option_name)
  return vim.api.nvim_get_option_value(option_name, { win = win })
end

---@param win integer
---@param option_name string
---@param rendered_option? RenderedOptionProps
---@return any
local function read_original(win, option_name, rendered_option)
  local value = read(win, option_name)
  if rendered_option and value == rendered_option.applied then
    return rendered_option.original
  end
  return value
end

---@param win integer
---@param option_name string
---@param option_value any
function window_option_guard.set_local(win, option_name, option_value)
  vim.api.nvim_set_option_value(
    option_name,
    option_value,
    { scope = 'local', win = win }
  )
end

---@param win integer
---@param window_options WindowOptionsProps
function window_option_guard.apply(win, window_options)
  if not vim.api.nvim_win_is_valid(win) then return end
  local buf = vim.api.nvim_win_get_buf(win)
  local saved_options = saved_options_by_window[win] or {}
  local rendered_options = rendered_options_by_buffer[buf] or {}
  for option_name, option_value in pairs(window_options) do
    local rendered_option = rendered_options[option_name]
    if saved_options[option_name] == nil then
      saved_options[option_name] =
        read_original(win, option_name, rendered_option)
    end
    if not rendered_option then
      rendered_option = { original = saved_options[option_name] }
      rendered_options[option_name] = rendered_option
    end
    rendered_option.applied = option_value
    window_option_guard.set_local(win, option_name, option_value)
  end
  saved_options_by_window[win] = saved_options
  rendered_options_by_buffer[buf] = rendered_options
end

---@param win integer
function window_option_guard.restore(win)
  local saved_options = saved_options_by_window[win]
  saved_options_by_window[win] = nil
  if not vim.api.nvim_win_is_valid(win) then return end
  if saved_options then
    for option_name, option_value in pairs(saved_options) do
      window_option_guard.set_local(win, option_name, option_value)
    end
    return
  end
  local buf = vim.api.nvim_win_get_buf(win)
  for option_name, rendered_option in
    pairs(rendered_options_by_buffer[buf] or {})
  do
    window_option_guard.set_local(
      win,
      option_name,
      read_original(win, option_name, rendered_option)
    )
  end
end

---@param buf integer
function window_option_guard.release(buf) rendered_options_by_buffer[buf] = nil end

return window_option_guard
