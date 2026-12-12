local WRITE_BINARY_MODE = 'wb'

---@class file_writer
local file_writer = {}

---@param path string
---@param content string
---@return boolean
function file_writer.write(path, content)
  local file = io.open(path, WRITE_BINARY_MODE)
  if not file then return false end
  file:write(content)
  file:close()
  return true
end

return file_writer
