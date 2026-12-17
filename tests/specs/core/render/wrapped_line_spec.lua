local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local wrapped_line = require 'scaled_markdown.core.render.wrapped_line'

local TEXT_WIDTH = 10

spec.describe('wrapped_line', function()
  spec.after_each(function() vim.wo.wrap = true end)

  spec.it('is a line wider than the text in a window that wraps', function()
    vim.wo.wrap = true
    expect.falsy(
      wrapped_line.does_wrap(0, ('a'):rep(TEXT_WIDTH), TEXT_WIDTH),
      'fits'
    )
    expect.truthy(
      wrapped_line.does_wrap(0, ('a'):rep(TEXT_WIDTH + 1), TEXT_WIDTH),
      'too long'
    )
    expect.truthy(
      wrapped_line.does_wrap(0, ('界'):rep(6), TEXT_WIDTH),
      'counts cells, not characters'
    )
  end)

  spec.it('is no line of a window that scrolls sideways', function()
    vim.wo.wrap = false
    expect.falsy(
      wrapped_line.does_wrap(0, ('a'):rep(TEXT_WIDTH + 1), TEXT_WIDTH),
      'never'
    )
  end)
end)
