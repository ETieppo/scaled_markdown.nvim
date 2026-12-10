local animation_player = require 'scaled_markdown.core.image.animation_player'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_demand = require 'scaled_markdown.core.image.image_demand'
local image_size = require 'scaled_markdown.core.image.image_size'
local lru_store = require 'scaled_markdown.core.cache.lru_store'

local CAPACITY = 64
local BYTE_BUDGET = 128 * 1024 * 1024
local FAILED_RESULT = false

---@class image_cache
local image_cache = {}

local cached_arts = lru_store.new()
local cached_bytes = 0

---@param key string
local function forget(key)
  local art = cached_arts.remove(key) --[[@as ImageArtProps|false|nil]]
  if not art then return end
  animation_player.forget(art.positioned_image_id)
  graphics_image_registry.release(art)
  cached_bytes = cached_bytes - art.byte_count
end

---@param kept_key string
---@param added_bytes integer
local function evict_over_budget(kept_key, added_bytes)
  ---@param key string
  ---@return boolean
  local function is_evictable(key)
    return key ~= kept_key and not image_demand.includes(key)
  end
  while
    cached_arts.count() > CAPACITY or cached_bytes + added_bytes > BYTE_BUDGET
  do
    local oldest_key = cached_arts.find_oldest(is_evictable)
    if not oldest_key then return end
    forget(oldest_key)
  end
end

---@param key string
---@param art ImageArtProps|false
local function store(key, art)
  forget(key)
  cached_arts.put(key, art)
  if art then cached_bytes = cached_bytes + art.byte_count end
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
  if cached_arts.get(exact_key) ~= nil then return exact_key end
  if cached_arts.get(box.source_key) == FAILED_RESULT then
    return box.source_key
  end
  return cached_arts.find_key(
    ---@param art ImageArtProps|false
    ---@return boolean
    function(art) return art and image_size.fits(art, box) or false end
  ) or exact_key
end

---@param key string
---@return ImageArtProps|false|nil
function image_cache.lookup(key) return cached_arts.lookup(key) end

---@param key string
---@param art ImageArtProps
---@return boolean
function image_cache.holds(key, art) return cached_arts.get(key) == art end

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
  for _, key in ipairs(cached_arts.keys()) do
    forget(key)
  end
end

---@return integer count
---@return integer bytes
function image_cache.usage() return cached_arts.count(), cached_bytes end

return image_cache
