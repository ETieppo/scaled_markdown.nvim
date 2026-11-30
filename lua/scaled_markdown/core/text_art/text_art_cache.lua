local KEY_SEPARATOR = '\31'
local LIST_VALUE_SEPARATOR = '\30'
local STYLE_ENTRY_FORMAT = '%s=%s'
local FAILED_RENDER_MARKER = false
local CACHE_CAPACITY = 256

---@class text_art_cache
---@field CAPACITY integer
local text_art_cache = {}

---@type table<string, TextArtProps|boolean>
local cached_art_by_key = {}
---@type table<string, integer>
local last_use_by_key = {}
local cached_count = 0
local use_counter = 0

---@param value any
---@return string
local function serialize_value(value)
  if type(value) == 'table' then
    ---@type string[]
    local items = {}
    for index, item in ipairs(value) do
      items[index] = tostring(item)
    end
    return table.concat(items, LIST_VALUE_SEPARATOR)
  end
  return tostring(value)
end

---@param style_props TextArtStyleProps
---@return string
local function serialize_style(style_props)
  ---@type table<string, any>
  local style_fields = style_props
  local style_names = vim.tbl_keys(style_fields)
  table.sort(style_names)
  ---@type string[]
  local entries = {}
  for index, style_name in ipairs(style_names) do
    entries[index] = STYLE_ENTRY_FORMAT:format(
      style_name,
      serialize_value(style_fields[style_name])
    )
  end
  return table.concat(entries, KEY_SEPARATOR)
end

---@param renderer string
---@param style_props TextArtStyleProps
---@param width integer
---@param text string
---@return string
function text_art_cache.build_key(renderer, style_props, width, text)
  return table.concat(
    { renderer, serialize_style(style_props), tostring(width), text },
    KEY_SEPARATOR
  )
end

---@param key string
local function mark_used(key)
  use_counter = use_counter + 1
  last_use_by_key[key] = use_counter
end

---@return string?
local function find_least_recently_used_key()
  ---@type string?
  local oldest_key = nil
  local oldest_use = math.huge
  for key, last_use in pairs(last_use_by_key) do
    if last_use < oldest_use then
      oldest_key, oldest_use = key, last_use
    end
  end
  return oldest_key
end

---@return (TextArtProps|boolean)?
local function evict_least_recently_used()
  local oldest_key = find_least_recently_used_key()
  if not oldest_key then return nil end
  local evicted_art = cached_art_by_key[oldest_key]
  cached_art_by_key[oldest_key] = nil
  last_use_by_key[oldest_key] = nil
  cached_count = cached_count - 1
  return evicted_art
end

---@param key string
---@return (TextArtProps|boolean)?
function text_art_cache.lookup(key)
  local cached_art = cached_art_by_key[key]
  if cached_art ~= nil then mark_used(key) end
  return cached_art
end

---@param key string
---@param art_lines? TextArtProps
---@return (TextArtProps|boolean)?
function text_art_cache.store(key, art_lines)
  if cached_art_by_key[key] == nil then cached_count = cached_count + 1 end
  cached_art_by_key[key] = art_lines or FAILED_RENDER_MARKER
  mark_used(key)
  if cached_count <= CACHE_CAPACITY then return nil end
  return evict_least_recently_used()
end

function text_art_cache.clear()
  cached_art_by_key = {}
  last_use_by_key = {}
  cached_count = 0
end

text_art_cache.CAPACITY = CACHE_CAPACITY

return text_art_cache
