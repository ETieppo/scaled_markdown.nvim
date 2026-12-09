local CORE_CONSTANTS = require 'scaled_markdown.core.constants'

local CACHE_KIND = 'cache'
local GENERATED_FOLDER = 'generated'
local PICTURE_FILE_FORMAT = '%s.png'
local PICTURE_FILE_PATTERN = '%.png$'
local WORK_FOLDER_FORMAT = 'work-%d-%d'
local WORK_FOLDER_PATTERN = '^work%-'
local KEY_SEPARATOR = '\31'
local BYTE_BUDGET = 64 * 1024 * 1024
local STALE_WORK_SECONDS = 3600
local IN_USE_SECONDS = 60
local FILE_TYPE = 'file'
local DIRECTORY_TYPE = 'directory'
local RECURSIVE_FLAGS = 'rf'
local PARENTS_FLAG = 'p'

---@class CachedPictureProps
---@field path string
---@field size integer
---@field modified integer

---@class generated_cache
local generated_cache = {}

local work_folder_count = 0

---@return string
function generated_cache.root()
  return vim.fs.joinpath(
    vim.fn.stdpath(CACHE_KIND),
    CORE_CONSTANTS.PLUGIN_NAME,
    GENERATED_FOLDER
  )
end

---@param generator_name string
---@return string
function generated_cache.directory(generator_name)
  return vim.fs.joinpath(generated_cache.root(), generator_name)
end

---@param parts string[]
---@return string
function generated_cache.build_key(parts)
  return vim.fn.sha256(table.concat(parts, KEY_SEPARATOR))
end

---@param generator_name string
---@param key string
---@return string
function generated_cache.path(generator_name, key)
  return vim.fs.joinpath(
    generated_cache.directory(generator_name),
    PICTURE_FILE_FORMAT:format(key)
  )
end

---@param generator_name string
---@return string
function generated_cache.create_work_folder(generator_name)
  work_folder_count = work_folder_count + 1
  local folder = vim.fs.joinpath(
    generated_cache.directory(generator_name),
    WORK_FOLDER_FORMAT:format(vim.fn.getpid(), work_folder_count)
  )
  generated_cache.remove_work_folder(folder)
  vim.fn.mkdir(folder, PARENTS_FLAG)
  return folder
end

---@param folder string
function generated_cache.remove_work_folder(folder)
  vim.fn.delete(folder, RECURSIVE_FLAGS)
end

---@param from string
---@param to string
---@return boolean
function generated_cache.move(from, to)
  local stat = vim.uv.fs_stat(from)
  if not stat or stat.type ~= FILE_TYPE or stat.size == 0 then return false end
  return vim.uv.fs_rename(from, to) == true
end

---@param work_path string
---@param generator_name string
---@param key string
---@return boolean
function generated_cache.keep(work_path, generator_name, key)
  return generated_cache.move(
    work_path,
    generated_cache.path(generator_name, key)
  )
end

---@param directory string
---@param now integer
---@return CachedPictureProps[]
local function collect_pictures(directory, now)
  ---@type CachedPictureProps[]
  local pictures = {}
  for name, entry_type in vim.fs.dir(directory) do
    local path = vim.fs.joinpath(directory, name)
    local stat = vim.uv.fs_stat(path)
    if
      stat
      and entry_type == FILE_TYPE
      and name:match(PICTURE_FILE_PATTERN)
    then
      pictures[#pictures + 1] =
        { path = path, size = stat.size, modified = stat.mtime.sec }
    elseif
      stat
      and entry_type == DIRECTORY_TYPE
      and name:match(WORK_FOLDER_PATTERN)
      and now - stat.mtime.sec > STALE_WORK_SECONDS
    then
      generated_cache.remove_work_folder(path)
    end
  end
  return pictures
end

---@param generator_name string
---@param byte_budget? integer
function generated_cache.prune(generator_name, byte_budget)
  local now = os.time()
  local pictures =
    collect_pictures(generated_cache.directory(generator_name), now)
  table.sort(
    pictures,
    ---@param left CachedPictureProps
    ---@param right CachedPictureProps
    ---@return boolean
    function(left, right) return left.modified > right.modified end
  )
  local kept_bytes = 0
  for _, picture in ipairs(pictures) do
    local is_in_use = now - picture.modified <= IN_USE_SECONDS
    if
      is_in_use or kept_bytes + picture.size <= (byte_budget or BYTE_BUDGET)
    then
      kept_bytes = kept_bytes + picture.size
    else
      vim.uv.fs_unlink(picture.path)
    end
  end
end

return generated_cache
