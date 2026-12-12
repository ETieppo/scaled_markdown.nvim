local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local heading_anchor = require 'scaled_markdown.core.link.heading_anchor'
local spec = require 'harness.spec'

spec.describe('heading_anchor', function()
  spec.it('builds anchors the way GitHub does', function()
    expect.equal(
      heading_anchor.slug 'Getting Started',
      'getting-started',
      'words'
    )
    expect.equal(
      heading_anchor.slug 'Install `lazy.nvim`',
      'install-lazynvim',
      'code'
    )
    expect.equal(
      heading_anchor.slug 'Built with [Neovim](https://neovim.io)',
      'built-with-neovim',
      'link text only'
    )
    expect.equal(
      heading_anchor.slug 'What’s new?',
      'whats-new',
      'punctuation'
    )
    expect.equal(heading_anchor.slug 'A - B', 'a---b', 'hyphens and spaces')
    expect.equal(
      heading_anchor.slug 'Café 漢字 🚀',
      'café-漢字-',
      'scripts'
    )
  end)

  spec.it('finds the row of a heading', function()
    local buf = buffer_factory.from_lines {
      '# Title',
      '',
      '## Setup ##',
      '',
      'Other',
      '=====',
      '',
      '## Setup',
    }
    expect.equal(heading_anchor.find_row(buf, 'title'), 0, 'atx')
    expect.equal(heading_anchor.find_row(buf, 'setup'), 2, 'closing hashes')
    expect.equal(heading_anchor.find_row(buf, 'other'), 4, 'setext')
    expect.equal(heading_anchor.find_row(buf, 'setup-1'), 7, 'duplicate')
    expect.equal(heading_anchor.find_row(buf, 'Title'), 0, 'any case')
    expect.is_nil(heading_anchor.find_row(buf, 'missing'), 'missing')
  end)

  spec.it('finds an HTML anchor', function()
    local buf = buffer_factory.from_lines {
      'text',
      '<a name="faq"></a>',
      '<div id="usage">',
    }
    expect.equal(heading_anchor.find_row(buf, 'faq'), 1, 'name')
    expect.equal(heading_anchor.find_row(buf, 'usage'), 2, 'id')
  end)
end)
