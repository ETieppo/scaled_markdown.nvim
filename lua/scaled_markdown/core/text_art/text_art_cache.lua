local cache_key = require 'scaled_markdown.core.cache.cache_key'
local lru_store = require 'scaled_markdown.core.cache.lru_store'

local LIST_VALUE_SEPARATOR = '\30'
local STYLE_ENTRY_FORMAT = '%s=%s'
local FAILED_RENDER_MARKER = false
local CACHE_CAPACITY = 256

---@class text_art_cache
---@field CAPACITY integer
local text_art_cache = { CAPACITY = CACHE_CAPACITY }

local cached_arts = lru_store.new()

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
  return cache_key.join(entries)
end

---@param renderer string
---@param style_props TextArtStyleProps
---@param width integer
---@param text string
---@return string
function text_art_cache.build_key(renderer, style_props, width, text)
  return cache_key.join {
    renderer,
    serialize_style(style_props),
    tostring(width),
    text,
  }
end

---@param key string
---@return (TextArtProps|boolean)?
function text_art_cache.lookup(key) return cached_arts.lookup(key) end

---@param key string
---@param art_lines? TextArtProps
---@return (TextArtProps|boolean)?
function text_art_cache.store(key, art_lines)
  cached_arts.put(key, art_lines or FAILED_RENDER_MARKER)
  if cached_arts.count() <= CACHE_CAPACITY then return nil end
  local oldest_key = cached_arts.find_oldest()
  return oldest_key and cached_arts.remove(oldest_key)
end

function text_art_cache.clear() cached_arts.clear() end

return text_art_cache
