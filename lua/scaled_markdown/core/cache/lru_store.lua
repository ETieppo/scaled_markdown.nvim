local usage_order = require 'scaled_markdown.core.cache.usage_order'

---@class lru_store
local lru_store = {}

---@return LruStoreProps
function lru_store.new()
  ---@type table<string, any>
  local value_by_key = {}
  local order = usage_order.new()
  local stored_count = 0
  ---@type LruStoreProps
  return {
    get = function(key) return value_by_key[key] end,

    lookup = function(key)
      local value = value_by_key[key]
      if value ~= nil then order.touch(key) end
      return value
    end,

    put = function(key, value)
      if value_by_key[key] == nil then stored_count = stored_count + 1 end
      value_by_key[key] = value
      order.touch(key)
    end,

    remove = function(key)
      local value = value_by_key[key]
      if value == nil then return nil end
      value_by_key[key] = nil
      order.forget(key)
      stored_count = stored_count - 1
      return value
    end,

    find_oldest = order.find_oldest,

    find_key = function(predicate)
      for key, value in pairs(value_by_key) do
        if predicate(value) then return key end
      end
      return nil
    end,

    keys = function() return vim.tbl_keys(value_by_key) end,

    count = function() return stored_count end,

    clear = function()
      value_by_key = {}
      order.clear()
      stored_count = 0
    end,
  }
end

return lru_store
