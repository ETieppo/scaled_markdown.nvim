local conversion_queue = require 'scaled_markdown.core.image.conversion_queue'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

local JOB_COUNT = 10
local MAX_RUNNING = 4
local SETTLE_MS = 20

---@return fun()[]
local function add_jobs()
  ---@type fun()[]
  local finishers = {}
  for _ = 1, JOB_COUNT do
    conversion_queue.add {
      is_wanted = function() return true end,
      run = function(on_done) finishers[#finishers + 1] = on_done end,
      on_dropped = function() end,
    }
  end
  vim.wait(SETTLE_MS)
  return finishers
end

spec.describe('conversion_queue', function()
  spec.it('runs a few conversions at a time', function()
    local finishers = add_jobs()
    expect.equal(#finishers, MAX_RUNNING, 'started')
    for index = 1, JOB_COUNT do
      finishers[index]()
      vim.wait(SETTLE_MS)
      expect.equal(
        #finishers,
        math.min(JOB_COUNT, MAX_RUNNING + index),
        'started after ' .. index
      )
    end
  end)

  spec.it('drops a conversion nothing wants anymore', function()
    local is_run, is_dropped = false, false
    conversion_queue.add {
      is_wanted = function() return false end,
      run = function(on_done)
        is_run = true
        on_done()
      end,
      on_dropped = function() is_dropped = true end,
    }
    vim.wait(SETTLE_MS)
    expect.falsy(is_run, 'run')
    expect.truthy(is_dropped, 'dropped')
  end)
end)
