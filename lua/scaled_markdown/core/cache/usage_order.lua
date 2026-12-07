---@class UsageOrderProps
---@field touch fun(key: string)
---@field forget fun(key: string)
---@field clear fun()
---@field find_oldest fun(is_eligible?: fun(key: string): boolean): string?

---@class usage_order
local usage_order = {}

---@return UsageOrderProps
function usage_order.new()
  ---@type table<string, integer>
  local last_use_by_key = {}
  local use_counter = 0
  ---@type UsageOrderProps
  return {
    touch = function(key)
      use_counter = use_counter + 1
      last_use_by_key[key] = use_counter
    end,

    forget = function(key) last_use_by_key[key] = nil end,

    clear = function() last_use_by_key = {} end,

    find_oldest = function(is_eligible)
      ---@type string?
      local oldest_key = nil
      local oldest_use = math.huge
      for key, last_use in pairs(last_use_by_key) do
        if last_use < oldest_use and (not is_eligible or is_eligible(key)) then
          oldest_key, oldest_use = key, last_use
        end
      end
      return oldest_key
    end,
  }
end

return usage_order
