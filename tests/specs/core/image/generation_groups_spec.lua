local expect = require 'harness.assertions'
local generation_groups = require 'scaled_markdown.core.image.generation_groups'
local spec = require 'harness.spec'

---@param key string
---@param size integer
---@return GenerationJobProps
local function build_job(key, size)
  return {
    key = key,
    text = key,
    path = key .. '.png',
    options = { size = size },
  }
end

---@param options table<string, any>
---@return string
local function build_key(options) return tostring(options.size) end

spec.describe('generation_groups', function()
  spec.it('puts jobs with the same key together, in the order met', function()
    local groups = generation_groups.group({
      build_job('a', 2),
      build_job('b', 1),
      build_job('c', 2),
    }, build_key)
    expect.equal(#groups, 2, 'groups')
    expect.deep_equal(groups[1].options, { size = 2 }, 'first options')
    expect.deep_equal(
      { groups[1].jobs[1].key, groups[1].jobs[2].key },
      { 'a', 'c' },
      'first group'
    )
    expect.deep_equal({ groups[2].jobs[1].key }, { 'b' }, 'second group')
  end)

  spec.it(
    'makes no group without jobs',
    function()
      expect.deep_equal(generation_groups.group({}, build_key), {}, 'groups')
    end
  )
end)
