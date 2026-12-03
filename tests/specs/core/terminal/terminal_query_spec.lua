local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'

spec.describe('terminal_query', function()
  spec.before_each(function() terminal_query.reset() end)

  spec.it('reads sixel support from primary device attributes', function()
    expect.truthy(terminal_query.handle_response '\27[?62;4;22c', 'changed')
    expect.truthy(terminal_query.identity().has_sixel, 'sixel')
    expect.truthy(terminal_query.handle_response '\27[?62;22c', 'changed again')
    expect.falsy(terminal_query.identity().has_sixel, 'no sixel')
  end)

  spec.it('does not mistake other attributes for sixel', function()
    terminal_query.handle_response '\27[?64;14;42c'
    expect.falsy(terminal_query.identity().has_sixel, 'no sixel')
  end)

  spec.it('reads the terminal name and version', function()
    terminal_query.handle_response '\27P>|kitty(0.35.2)\27\\'
    expect.deep_equal(
      terminal_query.identity(),
      { name = 'kitty', version = '0.35.2' },
      'parenthesized'
    )
    terminal_query.handle_response '\27P>|WezTerm 20240203-110809-5046fc22\27\\'
    expect.deep_equal(
      terminal_query.identity(),
      { name = 'wezterm', version = '20240203-110809-5046fc22' },
      'spaced'
    )
  end)

  spec.it('reports unchanged answers as no change', function()
    terminal_query.handle_response '\27[?62;4c'
    expect.falsy(terminal_query.handle_response '\27[?62;4c', 'same answer')
  end)

  spec.it('reads the background color from OSC 11', function()
    expect.truthy(
      terminal_query.handle_response '\27]11;rgb:1414/1919/1f1f',
      'changed'
    )
    expect.equal(
      terminal_query.identity().background_color,
      '#14191f',
      'four digits'
    )
    terminal_query.handle_response '\27]11;rgb:ff/80/00\27\\'
    expect.equal(
      terminal_query.identity().background_color,
      '#ff8000',
      'two digits'
    )
    terminal_query.handle_response '\27]11;rgb:f/0/8'
    expect.equal(
      terminal_query.identity().background_color,
      '#ff0088',
      'one digit'
    )
    terminal_query.handle_response '\27]11;rgba:0000/ffff/0000/ffff'
    expect.equal(
      terminal_query.identity().background_color,
      '#00ff00',
      'alpha ignored'
    )
  end)

  spec.it('rejects background channels longer than four digits', function()
    expect.falsy(
      terminal_query.handle_response '\27]11;rgb:12345/0000/0000',
      'too long'
    )
    expect.deep_equal(terminal_query.identity(), {}, 'untouched')
  end)

  spec.it('reports an unchanged background as no change', function()
    terminal_query.handle_response '\27]11;rgb:0000/0000/0000'
    expect.falsy(
      terminal_query.handle_response '\27]11;rgb:0000/0000/0000',
      'same background'
    )
  end)

  spec.it('ignores unrelated responses', function()
    expect.falsy(
      terminal_query.handle_response '\27]10;rgb:ffff/ffff/ffff\27\\',
      'osc'
    )
    expect.deep_equal(terminal_query.identity(), {}, 'untouched')
  end)
end)
