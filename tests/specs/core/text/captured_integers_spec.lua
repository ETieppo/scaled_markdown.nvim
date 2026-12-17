local captured_integers = require 'scaled_markdown.core.text.captured_integers'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

spec.describe('captured_integers', function()
  spec.it(
    'reads each number the pattern captures',
    function()
      expect.deep_equal(
        { captured_integers.read('12x34;', '^(%d+)x(%d+)()') },
        { 12, 34, 6 },
        'numbers and position'
      )
    end
  )

  spec.it(
    'reads nothing from another text',
    function()
      expect.deep_equal(
        { captured_integers.read('cat', '(%d+)x(%d+)') },
        {},
        'no numbers'
      )
    end
  )
end)
