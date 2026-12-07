local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

spec.describe('conversion_warning', function()
  spec.after_each(function() conversion_warning.reset() end)

  spec.it(
    'names the last error line without its source location',
    function()
      expect.equal(
        conversion_warning.describe({ 'magick' }, {
          code = 1,
          signal = 0,
          stderr = "first\nmogrify: unable to write file `a.six' @ error/blob.c/WriteBlob/3594.\n",
        }),
        "mogrify: unable to write file `a.six'",
        'last line'
      )
    end
  )

  spec.it('names the program when it printed nothing', function()
    expect.equal(
      conversion_warning.describe(
        { '/usr/bin/magick' },
        { code = 124, signal = 9 }
      ),
      'magick timed out',
      'timeout'
    )
    expect.equal(
      conversion_warning.describe({ 'magick' }, { code = 2, signal = 0 }),
      'magick exited with code 2',
      'exit code'
    )
  end)

  spec.it('warns once per file until reset', function()
    local notifications = stub.spy(vim, 'notify')
    conversion_warning.report('/a/cat.png', 'keeps its label', 'no space')
    conversion_warning.report('/a/cat.png', 'keeps its label', 'no space')
    expect.equal(#notifications, 1, 'once')
    expect.equal(
      notifications[1][1],
      '[scaled_markdown] cat.png keeps its label: no space',
      'message'
    )
    conversion_warning.reset()
    conversion_warning.report('/a/cat.png', 'keeps its label', 'no space')
    expect.equal(#notifications, 2, 'again after reset')
  end)
end)
