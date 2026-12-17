local generated_cache = require 'scaled_markdown.core.image.generated_cache'
local stub = require 'harness.stub'

local PNG_HEADER = '\137PNG\r\n\26\n\0\0\0\13IHDR'

---@class generated_cache_folder
local generated_cache_folder = {}

---@return string
function generated_cache_folder.install()
  local root = vim.fn.tempname()
  stub.replace(generated_cache, 'root', function() return root end)
  return root
end

---@param path string
---@param width integer
---@param height integer
function generated_cache_folder.write_png(path, width, height)
  vim.fn.mkdir(vim.fs.dirname(path), 'p')
  local file = assert(io.open(path, 'wb'))
  file:write(
    PNG_HEADER,
    string.char(0, 0, math.floor(width / 256), width % 256),
    string.char(0, 0, math.floor(height / 256), height % 256)
  )
  file:close()
end

---@param width integer
---@param height integer
---@return string path
function generated_cache_folder.write_picture(width, height)
  local path = vim.fn.tempname() .. '.png'
  generated_cache_folder.write_png(path, width, height)
  return path
end

return generated_cache_folder
