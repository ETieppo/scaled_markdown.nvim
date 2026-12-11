local file_reader = require 'scaled_markdown.core.file.file_reader'
local plugin_cache_folder =
  require 'scaled_markdown.core.file.plugin_cache_folder'

local CACHE_FILE_NAME = 'font_catalog.mpack'
local FORMAT_VERSION = 1
local WRITE_MODE = 'wb'
local CREATE_PARENTS = 'p'

---@class font_catalog_store
local font_catalog_store = {}

---@param content string
---@return table<string, FontCatalogRecordProps>
local function decode_records(content)
  local ok, stored = pcall(vim.mpack.decode, content)
  if not ok or type(stored) ~= 'table' then return {} end
  ---@cast stored FontCatalogStoredProps
  if stored.version ~= FORMAT_VERSION or type(stored.records) ~= 'table' then
    return {}
  end
  return stored.records
end

---@return table<string, FontCatalogRecordProps>
function font_catalog_store.load()
  return decode_records(
    file_reader.read(plugin_cache_folder.path(CACHE_FILE_NAME)) or ''
  )
end

---@param records table<string, FontCatalogRecordProps>
function font_catalog_store.save(records)
  local path = plugin_cache_folder.path(CACHE_FILE_NAME)
  vim.fn.mkdir(vim.fs.dirname(path), CREATE_PARENTS)
  local file = io.open(path, WRITE_MODE)
  if not file then return end
  ---@type FontCatalogStoredProps
  local stored = { version = FORMAT_VERSION, records = records }
  file:write(vim.mpack.encode(stored))
  file:close()
end

return font_catalog_store
