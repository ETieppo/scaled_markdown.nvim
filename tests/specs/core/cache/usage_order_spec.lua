local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local usage_order = require 'scaled_markdown.core.cache.usage_order'

---@param keys string[]
---@return UsageOrderProps
local function touched(keys)
  local order = usage_order.new()
  for _, key in ipairs(keys) do
    order.touch(key)
  end
  return order
end

spec.describe('usage_order', function()
  spec.it(
    'finds the key used longest ago',
    function()
      expect.equal(touched({ 'a', 'b', 'a' }).find_oldest(), 'b', 'oldest')
    end
  )

  spec.it('skips keys that are not eligible', function()
    local oldest = touched({ 'a', 'b' }).find_oldest(
      function(key) return key ~= 'a' end
    )
    expect.equal(oldest, 'b', 'oldest')
  end)

  spec.it('drops forgotten keys', function()
    local order = touched { 'a', 'b' }
    order.forget 'a'
    expect.equal(order.find_oldest(), 'b', 'oldest')
    order.clear()
    expect.is_nil(order.find_oldest(), 'cleared')
  end)
end)
