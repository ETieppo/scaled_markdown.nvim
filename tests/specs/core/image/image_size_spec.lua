local expect = require 'harness.assertions'
local image_size = require 'scaled_markdown.core.image.image_size'
local spec = require 'harness.spec'

local MAX_COLUMNS = 80

spec.describe('image_size', function()
  spec.it('converts css pixel widths at ten pixels per column', function()
    expect.equal(image_size.parse_width('750', MAX_COLUMNS), 75, 'bare')
    expect.equal(image_size.parse_width('300px', MAX_COLUMNS), 30, 'px')
  end)

  spec.it(
    'converts percentage widths against the available columns',
    function()
      expect.equal(image_size.parse_width('50%', MAX_COLUMNS), 40, 'percent')
    end
  )

  spec.it('ignores widths it cannot read', function()
    expect.is_nil(image_size.parse_width('auto', MAX_COLUMNS), 'auto')
    expect.is_nil(image_size.parse_width(nil, MAX_COLUMNS), 'absent')
  end)

  spec.it('reads a height in css pixels only', function()
    expect.equal(image_size.parse_height '40', 40, 'bare')
    expect.equal(image_size.parse_height '40px', 40, 'px')
    expect.is_nil(image_size.parse_height '50%', 'percent')
    expect.is_nil(image_size.parse_height '0', 'zero')
    expect.is_nil(image_size.parse_height(nil), 'absent')
  end)
end)
