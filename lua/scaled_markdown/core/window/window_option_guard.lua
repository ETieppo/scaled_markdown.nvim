---@class window_option_guard
local window_option_guard = {}

---@type table<integer, WindowOptionsProps>
local saved_options_by_window = {}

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
  local saved_options = saved_options_by_window[win] or {}
  for option_name, option_value in pairs(window_options) do
    if saved_options[option_name] == nil then
      saved_options[option_name] =
        vim.api.nvim_get_option_value(option_name, { win = win })
    end
    window_option_guard.set_local(win, option_name, option_value)
  end
  saved_options_by_window[win] = saved_options
end

---@param win integer
function window_option_guard.restore(win)
  local saved_options = saved_options_by_window[win]
  saved_options_by_window[win] = nil
  if not saved_options or not vim.api.nvim_win_is_valid(win) then return end
  for option_name, option_value in pairs(saved_options) do
    window_option_guard.set_local(win, option_name, option_value)
  end
end

return window_option_guard
