local expect = require 'harness.assertions'
local heading_anchor = require 'scaled_markdown.core.link.heading_anchor'
local spec = require 'harness.spec'

spec.describe('heading_anchor with inline markup', function()
  spec.it('ignores HTML tags and comments', function()
    expect.equal(heading_anchor.slug 'Press <kbd>K</kbd>', 'press-k', 'tags')
    expect.equal(heading_anchor.slug 'One<br>Two', 'onetwo', 'line break')
    expect.equal(
      heading_anchor.slug 'Title <!-- omit in toc -->',
      'title-',
      'comment'
    )
  end)

  spec.it(
    'decodes entities',
    function()
      expect.equal(
        heading_anchor.slug 'Q&amp;A&nbsp;notes',
        'qanotes',
        'entities'
      )
    end
  )

  spec.it('leaves images out', function()
    expect.equal(
      heading_anchor.slug '![Logo](logo.svg) Install',
      '-install',
      'markdown'
    )
    expect.equal(
      heading_anchor.slug '<img src="logo.svg" alt="Logo"> Install',
      '-install',
      'HTML'
    )
  end)
end)
