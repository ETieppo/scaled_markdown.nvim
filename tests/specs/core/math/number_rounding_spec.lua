local expect = require 'harness.assertions'
local number_rounding = require 'scaled_markdown.core.math.number_rounding'
local spec = require 'harness.spec'

spec.describe('number_rounding', function()
  spec.it('rounds to the nearest integer', function()
    expect.equal(number_rounding.round(1.4), 1, 'down')
    expect.equal(number_rounding.round(1.5), 2, 'up')
  end)

  spec.it('never goes below the minimum', function()
    expect.equal(number_rounding.round_at_least(0.2, 1), 1, 'minimum')
    expect.equal(number_rounding.round_at_least(2.6, 1), 3, 'above it')
  end)
end)
