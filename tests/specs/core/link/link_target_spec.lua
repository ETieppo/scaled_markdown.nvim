local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local link_target = require 'scaled_markdown.core.link.link_target'
local spec = require 'harness.spec'

local DOCUMENT = '/notes/guide/README.md'

---@return integer
local function open_document()
  local buf = buffer_factory.from_lines { '# Guide' }
  vim.api.nvim_buf_set_name(buf, DOCUMENT)
  return buf
end

spec.describe('link_target', function()
  spec.it('sends addresses with a scheme to the system', function()
    local buf = open_document()
    expect.deep_equal(
      link_target.resolve(buf, 'https://neovim.io/doc'),
      { kind = 'external', location = 'https://neovim.io/doc' },
      'web'
    )
    expect.equal(
      link_target.resolve(buf, 'mailto:a@b.c').kind,
      'external',
      'mail'
    )
  end)

  spec.it('jumps inside the document for an anchor', function()
    local buf = open_document()
    expect.deep_equal(link_target.resolve(buf, '#setup'), {
      kind = 'anchor',
      location = DOCUMENT,
      anchor = 'setup',
    }, 'anchor')
  end)

  spec.it('resolves files from the document folder', function()
    local buf = open_document()
    expect.deep_equal(link_target.resolve(buf, '../other.md#usage'), {
      kind = 'file',
      location = '/notes/other.md',
      anchor = 'usage',
    }, 'relative with anchor')
    expect.deep_equal(link_target.resolve(buf, 'my%20file.md?raw=1'), {
      kind = 'file',
      location = '/notes/guide/my file.md',
    }, 'encoded, with a query')
    expect.is_nil(link_target.resolve(buf, '  '), 'empty')
  end)
end)
