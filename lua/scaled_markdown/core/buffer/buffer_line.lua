---@class buffer_line
local buffer_line = {}

---@param buf integer
---@param row integer
---@return string
function buffer_line.read(buf, row)
  return vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ''
end

return buffer_line
