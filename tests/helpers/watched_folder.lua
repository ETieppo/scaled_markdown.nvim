local file_writer = require 'scaled_markdown.core.file.file_writer'
local image_file_watcher =
  require 'scaled_markdown.core.image.image_file_watcher'

local DEFAULT_BUFFER = 1

---@class watched_folder
---@field change_count integer
local watched_folder = { change_count = 0 }

local directory = ''

---@param name string
function watched_folder.start(name)
  directory =
    vim.fs.joinpath(vim.uv.fs_realpath(vim.fs.dirname(vim.fn.tempname())), name)
  vim.fn.mkdir(directory, 'p')
  watched_folder.change_count = 0
  image_file_watcher.reset()
  image_file_watcher.set_listener(
    function() watched_folder.change_count = watched_folder.change_count + 1 end
  )
end

function watched_folder.stop()
  image_file_watcher.reset()
  vim.fn.delete(directory, 'rf')
end

---@param name string
---@return string
function watched_folder.path(name) return vim.fs.joinpath(directory, name) end

---@param name string
---@param content string
function watched_folder.write(name, content)
  assert(file_writer.write(watched_folder.path(name), content))
end

---@param name string
---@param buf? integer
function watched_folder.watch(name, buf)
  image_file_watcher.add(buf or DEFAULT_BUFFER, watched_folder.path(name))
  image_file_watcher.sync()
end

---@param buf? integer
function watched_folder.release(buf)
  image_file_watcher.clear(buf or DEFAULT_BUFFER)
  image_file_watcher.sync()
end

---@param timeout_ms integer
---@return boolean
function watched_folder.wait_for_change(timeout_ms)
  return (
    vim.wait(timeout_ms, function() return watched_folder.change_count > 0 end)
  )
end

return watched_folder
