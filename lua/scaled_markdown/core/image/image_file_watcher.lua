local image_source = require 'scaled_markdown.core.image.image_source'

local SETTLE_MS = 150
local STARTUP_CHECK_MS = 500
local MISSING_VERSION = ''

---@class WatchedDirectoryProps
---@field handle uv.uv_fs_event_t
---@field names table<string, boolean>
---@field has_reported? boolean

---@class image_file_watcher
local image_file_watcher = {}

---@type table<integer, table<string, boolean>>
local paths_by_buffer = {}
---@type table<string, WatchedDirectoryProps>
local watched_by_directory = {}
---@type uv.uv_timer_t?
local settle_timer = nil
---@type (fun())?
local change_listener = nil

local function report_once_settled()
  settle_timer = settle_timer or assert(vim.uv.new_timer())
  settle_timer:start(
    SETTLE_MS,
    0,
    vim.schedule_wrap(function()
      if change_listener then change_listener() end
    end)
  )
end

---@param directory string
---@param names table<string, boolean>
---@return table<string, string>
local function read_versions(directory, names)
  ---@type table<string, string>
  local version_by_name = {}
  for name in pairs(names) do
    version_by_name[name] = image_source.version(
      vim.fs.joinpath(directory, name)
    ) or MISSING_VERSION
  end
  return version_by_name
end

---@param directory string
---@param watched WatchedDirectoryProps
local function check_after_startup(directory, watched)
  local names = watched.names
  local started_versions = read_versions(directory, names)
  vim.defer_fn(function()
    if watched_by_directory[directory] ~= watched then return end
    if watched.has_reported then return end
    if
      not vim.deep_equal(read_versions(directory, names), started_versions)
    then
      report_once_settled()
    end
  end, STARTUP_CHECK_MS)
end

---@param directory string
---@param names table<string, boolean>
local function watch(directory, names)
  local watched = watched_by_directory[directory]
  if watched then
    watched.names = names
    return
  end
  local handle = vim.uv.new_fs_event()
  if not handle then return end
  local is_started = handle:start(directory, {}, function(err, filename)
    local current = watched_by_directory[directory]
    if err or not current then return end
    if filename and not current.names[filename] then return end
    current.has_reported = true
    report_once_settled()
  end)
  if not is_started then
    handle:close()
    return
  end
  ---@type WatchedDirectoryProps
  local started = { handle = handle, names = names }
  watched_by_directory[directory] = started
  check_after_startup(directory, started)
end

---@param directory string
local function unwatch(directory)
  watched_by_directory[directory].handle:close()
  watched_by_directory[directory] = nil
end

---@return table<string, table<string, boolean>>
local function collect_names_by_directory()
  ---@type table<string, table<string, boolean>>
  local names_by_directory = {}
  for _, paths in pairs(paths_by_buffer) do
    for path in pairs(paths) do
      local directory = vim.fs.dirname(path)
      names_by_directory[directory] = names_by_directory[directory] or {}
      names_by_directory[directory][vim.fs.basename(path)] = true
    end
  end
  return names_by_directory
end

---@param buf integer
function image_file_watcher.clear(buf) paths_by_buffer[buf] = nil end

---@param buf integer
---@param path string?
function image_file_watcher.add(buf, path)
  if not path then return end
  local paths = paths_by_buffer[buf] or {}
  paths_by_buffer[buf] = paths
  paths[path] = true
  local target = vim.uv.fs_realpath(path)
  if target then paths[target] = true end
end

function image_file_watcher.sync()
  local names_by_directory = collect_names_by_directory()
  for _, directory in ipairs(vim.tbl_keys(watched_by_directory)) do
    if not names_by_directory[directory] then unwatch(directory) end
  end
  for directory, names in pairs(names_by_directory) do
    watch(directory, names)
  end
end

---@param listener fun()
function image_file_watcher.set_listener(listener) change_listener = listener end

function image_file_watcher.reset()
  if settle_timer then settle_timer:stop() end
  paths_by_buffer = {}
  image_file_watcher.sync()
end

---@return string[]
function image_file_watcher.watched_directories()
  return vim.tbl_keys(watched_by_directory)
end

return image_file_watcher
