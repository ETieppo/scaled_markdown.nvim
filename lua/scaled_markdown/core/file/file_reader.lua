local READ_BINARY_MODE = 'rb'
local READ_ALL_FORMAT = '*a'

---@class file_reader
local file_reader = {}

---@param path string
---@param amount string|integer
---@return string?
local function read_amount(path, amount)
  local file = io.open(path, READ_BINARY_MODE)
  if not file then return nil end
  ---@type string?
  local content = file:read(amount)
  file:close()
  return content
end

---@param path string
---@return string?
function file_reader.read(path) return read_amount(path, READ_ALL_FORMAT) end

---@param path string
---@param byte_count integer
---@return string?
function file_reader.read_prefix(path, byte_count)
  return read_amount(path, byte_count)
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
