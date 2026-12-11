local expect = require 'harness.assertions'
local link_mask = require 'scaled_markdown.core.text.link_mask'
local spec = require 'harness.spec'

spec.describe('link_mask', function()
  spec.it('flags every character of a piece', function()
    expect.equal(link_mask.of('aé─', true), '111', 'multibyte link')
    expect.equal(link_mask.of('ab', false), '00', 'text')
    expect.equal(link_mask.of('', true), '', 'empty')
  end)

  spec.it('tells whether a mask has a link', function()
    expect.truthy(link_mask.has_link '0010', 'link')
    expect.falsy(link_mask.has_link '000', 'no link')
    expect.falsy(link_mask.has_link(nil), 'no mask')
  end)

  spec.it(
    'groups characters into runs',
    function()
      expect.deep_equal(link_mask.runs('see é docs', '0000001111'), {
        { text = 'see é ', is_link = false },
        { text = 'docs', is_link = true },
      }, 'runs')
    end
  )

  spec.it(
    'follows wrapped lines past dropped spaces',
    function()
      expect.deep_equal(
        link_mask.split_lines(
          'read  the docs',
          '00000011111111',
          { 'read', 'the docs' }
        ),
        { '0000', '11101111' },
        'line masks'
      )
    end
  )

  spec.it(
    'follows words split inside a link',
    function()
      expect.deep_equal(
        link_mask.split_lines('a bcdef', '0011111', { 'a', 'bcd', 'ef' }),
        { '0', '111', '11' },
        'pieces'
      )
    end
  )
end)
