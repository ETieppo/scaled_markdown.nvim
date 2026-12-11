local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local generated_cache = require 'scaled_markdown.core.image.generated_cache'
local temporary_directory =
  require 'scaled_markdown.core.file.temporary_directory'

local FOLDER_NAME = 'sized'
local WORK_FILE = 'copy.png'
local BYTE_BUDGET = 32 * 1024 * 1024

---@class sized_copy
local sized_copy = {}

---@type table<string, (fun(path: string?))[]>
local listeners_by_path = {}

---@param path string
---@return boolean
local function is_kept(path)
  local stat = vim.uv.fs_stat(path)
  if not stat or stat.size == 0 then return false end
  local now = os.time()
  vim.uv.fs_utime(path, now, now)
  return true
end

---@param path string
---@param is_made boolean
local function finish(path, is_made)
  local listeners = listeners_by_path[path]
  listeners_by_path[path] = nil
  if is_made then generated_cache.prune(FOLDER_NAME, BYTE_BUDGET) end
  for _, listener in ipairs(listeners) do
    listener(is_made and path or nil)
  end
end

---@param key string
---@return string
local function resolve_path(key)
  return generated_cache.path(FOLDER_NAME, generated_cache.build_key { key })
end

---@param key string
---@return string? path
function sized_copy.find(key)
  local path = resolve_path(key)
  if listeners_by_path[path] or not is_kept(path) then return nil end
  return path
end

---@param key string
---@param build_command fun(path: string): string[]
---@param on_done fun(path: string?)
function sized_copy.request(key, build_command, on_done)
  local path = resolve_path(key)
  local listeners = listeners_by_path[path]
  if listeners then
    listeners[#listeners + 1] = on_done
    return
  end
  if is_kept(path) then return on_done(path) end
  listeners_by_path[path] = { on_done }
  local is_writable, work_folder =
    pcall(generated_cache.create_work_folder, FOLDER_NAME)
  if not is_writable then return finish(path, false) end
  local work_path = vim.fs.joinpath(work_folder, WORK_FILE)
  conversion_process.run(build_command(work_path), function(result)
    local is_made = result.code == 0
      and generated_cache.keep(
        work_path,
        FOLDER_NAME,
        generated_cache.build_key { key }
      )
    temporary_directory.remove(work_folder)
    finish(path, is_made)
  end)
end

return sized_copy
