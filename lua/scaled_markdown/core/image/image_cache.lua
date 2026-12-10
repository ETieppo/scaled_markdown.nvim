local animation_player = require 'scaled_markdown.core.image.animation_player'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_size = require 'scaled_markdown.core.image.image_size'
local usage_order = require 'scaled_markdown.core.cache.usage_order'

local CAPACITY = 64
local BYTE_BUDGET = 128 * 1024 * 1024
local FAILED_RESULT = false

---@class image_cache
local image_cache = {}

---@type table<string, ImageArtProps|false>
local cached_art_by_key = {}
local order = usage_order.new()
local cached_count = 0
local cached_bytes = 0

---@param key string
local function forget(key)
  local art = cached_art_by_key[key]
  if art == nil then return end
  if art then
    animation_player.forget(art.positioned_image_id)
    graphics_image_registry.release(art)
    cached_bytes = cached_bytes - art.byte_count
  end
  cached_art_by_key[key] = nil
  order.forget(key)
  cached_count = cached_count - 1
end

---@param kept_key string
---@param added_bytes integer
local function evict_over_budget(kept_key, added_bytes)
  ---@param key string
  ---@return boolean
  local function is_evictable(key)
    return key ~= kept_key and not image_demand.includes(key)
  end
  while cached_count > CAPACITY or cached_bytes + added_bytes > BYTE_BUDGET do
    local oldest_key = order.find_oldest(is_evictable)
    if not oldest_key then return end
    forget(oldest_key)
  end
end

---@param key string
---@param art ImageArtProps|false
local function store(key, art)
  forget(key)
  cached_art_by_key[key] = art
  cached_count = cached_count + 1
  if art then cached_bytes = cached_bytes + art.byte_count end
  order.touch(key)
  evict_over_budget(key, 0)
end

---@param key string
---@param art ImageArtProps
function image_cache.store(key, art) store(key, art) end

---@param box ImageBoxProps
function image_cache.store_failure(box) store(box.source_key, FAILED_RESULT) end

---@param box ImageBoxProps
---@return string
function image_cache.resolve_key(box)
  local exact_key = image_size.build_key(box)
  if cached_art_by_key[exact_key] ~= nil then return exact_key end
  if cached_art_by_key[box.source_key] == FAILED_RESULT then
    return box.source_key
  end
  for key, art in pairs(cached_art_by_key) do
    if art and image_size.fits(art, box) then return key end
  end
  return exact_key
end

---@param key string
---@return ImageArtProps|false|nil
function image_cache.lookup(key)
  local art = cached_art_by_key[key]
  if art ~= nil then order.touch(key) end
  return art
end

---@param key string
---@param art ImageArtProps
---@return boolean
function image_cache.holds(key, art) return cached_art_by_key[key] == art end

---@param key string
---@param byte_count integer
---@return integer
function image_cache.reserve_bytes(key, byte_count)
  evict_over_budget(key, byte_count)
  return math.max(0, BYTE_BUDGET - cached_bytes)
end

---@param art ImageArtProps
---@param byte_count integer
function image_cache.add_bytes(art, byte_count)
  art.byte_count = art.byte_count + byte_count
  cached_bytes = cached_bytes + byte_count
end

function image_cache.clear()
  for key in pairs(cached_art_by_key) do
    forget(key)
  end
end

---@return integer count
---@return integer bytes
function image_cache.usage() return cached_count, cached_bytes end

return image_cache
