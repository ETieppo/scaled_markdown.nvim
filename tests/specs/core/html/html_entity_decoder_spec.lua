local expect = require 'harness.assertions'
local html_entity_decoder =
  require 'scaled_markdown.core.html.html_entity_decoder'
local spec = require 'harness.spec'

local REPLACEMENT_CHARACTER = '\u{FFFD}'

spec.describe('html_entity_decoder', function()
  spec.it(
    'decodes named entities',
    function()
      expect.equal(
        html_entity_decoder.decode 'Q&amp;A&nbsp;notes &copy; &rarr; &lbrack;',
        'Q&A\u{A0}notes © → [',
        'names'
      )
    end
  )

  spec.it(
    'decodes decimal and hexadecimal references',
    function()
      expect.equal(
        html_entity_decoder.decode '&#65;&#x1F680;&#X42;',
        'A🚀B',
        'numbers'
      )
    end
  )

  spec.it('decodes each reference once', function()
    expect.equal(html_entity_decoder.decode '&amp;lt;', '&lt;', 'name')
    expect.equal(html_entity_decoder.decode '&#38;lt;', '&lt;', 'number')
  end)

  spec.it(
    'leaves what is not an entity',
    function()
      expect.equal(
        html_entity_decoder.decode 'a & b &bogus; &amp',
        'a & b &bogus; &amp',
        'text'
      )
    end
  )

  spec.it('replaces characters that cannot be shown', function()
    for _, reference in ipairs {
      '&#0;',
      '&#27;',
      '&#x9B;',
      '&#xD800;',
      '&#x110000;',
      '&#99999999999999999999;',
    } do
      expect.equal(
        html_entity_decoder.decode(reference),
        REPLACEMENT_CHARACTER,
        reference
      )
    end
  end)
end)
