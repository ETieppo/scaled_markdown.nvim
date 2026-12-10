local expect = require 'harness.assertions'
local iterm_image = require 'scaled_markdown.core.terminal.iterm_image'
local spec = require 'harness.spec'

local CONTENT = '\255\216\0\7\27picture'

spec.describe('iterm_image', function()
  spec.it('draws a picture at its size without moving the cursor', function()
    local options, encoded =
      iterm_image.build(CONTENT, 640, 360):match '^\27%]1337;File=(.-):(.*)\7$'
    expect.equal(
      options,
      ('inline=1;size=%d;width=640px;height=360px;'):format(#CONTENT)
        .. 'preserveAspectRatio=0;doNotMoveCursor=1',
      'options'
    )
    expect.equal(vim.base64.decode(encoded or ''), CONTENT, 'content')
  end)

  spec.it('reads the size back', function()
    local width, height =
      iterm_image.read_size(iterm_image.build(CONTENT, 640, 360))
    expect.equal(width, 640, 'width')
    expect.equal(height, 360, 'height')
    expect.is_nil(iterm_image.read_size '\27P0;1;0q"1;1;4;2', 'not sixel')
  end)
end)
