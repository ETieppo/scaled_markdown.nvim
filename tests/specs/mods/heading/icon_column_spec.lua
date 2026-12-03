local CORE_CONSTANTS = require 'scaled_markdown.core.constants'
local expect = require 'harness.assertions'
local icon_column = require 'scaled_markdown.mods.heading.icon_column'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

spec.describe('icon_column', function()
  spec.before_each(function() plugin_session.start() end)

  spec.it('takes no space without an icon', function()
    expect.equal(icon_column.measure { icon_gap = ' ' }, 0, 'no icon')
    expect.equal(icon_column.measure { icon = '', icon_gap = ' ' }, 0, 'empty')
    expect.deep_equal(icon_column.build({ icon_gap = ' ' }, true), {}, 'chunks')
  end)

  spec.it(
    'measures the icon with its gap',
    function()
      expect.equal(
        icon_column.measure { icon = 'X', icon_gap = '  ' },
        3,
        'width'
      )
    end
  )

  spec.it('places the icon by position', function()
    expect.equal(icon_column.row({ icon_position = 'top' }, 5), 1, 'top')
    expect.equal(icon_column.row({ icon_position = 'middle' }, 5), 3, 'middle')
    expect.equal(icon_column.row({ icon_position = 'bottom' }, 5), 5, 'bottom')
    expect.equal(icon_column.row({}, 4), 2, 'middle by default')
  end)

  spec.it(
    'fills other rows with blanks of the same width',
    function()
      expect.deep_equal(
        icon_column.build({ icon = 'X', icon_gap = ' ' }, false),
        { { '  ', CORE_CONSTANTS.PADDING_HIGHLIGHT } },
        'blank row'
      )
    end
  )

  spec.it('draws the icon followed by its gap', function()
    local chunks = icon_column.build({ icon = 'X', icon_gap = ' ' }, true)
    expect.equal(chunks[1][1], 'X', 'icon')
    expect.deep_equal(
      chunks[#chunks],
      { ' ', CORE_CONSTANTS.PADDING_HIGHLIGHT },
      'gap'
    )
  end)
end)
