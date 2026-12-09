local KEY_SEPARATOR = '\31'

---@class inline_picture_wrap
local inline_picture_wrap = {}

---@type table<integer, table<string, boolean>>
local split_keys_by_buffer = {}
---@type (fun())?
local changed_listener = nil

---@param win integer
---@param row integer
---@param col integer
---@return string
local function build_key(win, row, col)
  local buf = vim.api.nvim_win_get_buf(win)
  local window = vim.fn.getwininfo(win)[1]
  return table.concat({
    vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or '',
    col,
    window.width - window.textoff,
  }, KEY_SEPARATOR)
end

---@param win integer
---@param row integer
---@param col integer
---@return boolean
local function is_split_in(win, row, col)
  local keys = split_keys_by_buffer[vim.api.nvim_win_get_buf(win)]
  return keys ~= nil
    and vim.wo[win].wrap
    and keys[build_key(win, row, col)] == true
end

---@param win integer
---@param row integer
---@param col integer
---@return boolean
function inline_picture_wrap.is_split(win, row, col)
  for _, shown_win in ipairs(vim.fn.win_findbuf(vim.api.nvim_win_get_buf(win))) do
    if is_split_in(shown_win, row, col) then return true end
  end
  return false
end

---@param win integer
---@param row integer
---@param col integer
function inline_picture_wrap.report_split(win, row, col)
  if is_split_in(win, row, col) then return end
  local buf = vim.api.nvim_win_get_buf(win)
  split_keys_by_buffer[buf] = split_keys_by_buffer[buf] or {}
  split_keys_by_buffer[buf][build_key(win, row, col)] = true
  if changed_listener then changed_listener() end
end

---@param buf integer
function inline_picture_wrap.release(buf) split_keys_by_buffer[buf] = nil end

---@param listener fun()
function inline_picture_wrap.set_changed_listener(listener)
  changed_listener = listener
end

return inline_picture_wrap
