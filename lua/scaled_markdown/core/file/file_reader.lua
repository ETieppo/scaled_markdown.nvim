local READ_BINARY_MODE = 'rb'
local READ_ALL_FORMAT = '*a'

---@class file_reader
local file_reader = {}

---@param path string
---@return string?
function file_reader.read(path)
  local file = io.open(path, READ_BINARY_MODE)
  if not file then return nil end
  ---@type string?
  local content = file:read(READ_ALL_FORMAT)
  file:close()
  return content
end

---@param directory string
---@param name_pattern string
---@return string[]
function file_reader.list_sorted(directory, name_pattern)
  ---@type string[]
  local paths = {}
  for name in vim.fs.dir(directory) do
    if name:match(name_pattern) then
      paths[#paths + 1] = vim.fs.joinpath(directory, name)
    end
  end
  table.sort(paths)
  return paths
end

return file_reader
