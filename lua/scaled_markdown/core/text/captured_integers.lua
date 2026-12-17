---@class captured_integers
local captured_integers = {}

---@param text string
---@param pattern string
---@return integer? ...
function captured_integers.read(text, pattern)
  return unpack(vim.tbl_map(tonumber, { text:match(pattern) }))
end

return captured_integers
