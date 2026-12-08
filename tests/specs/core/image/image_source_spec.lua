local expect = require 'harness.assertions'
local image_source = require 'scaled_markdown.core.image.image_source'
local spec = require 'harness.spec'

local IMAGE_NAME = 'cat image.png'

---@type string
local directory
---@type integer
local buf

spec.describe('image_source', function()
  spec.before_each(function()
    directory = vim.fn.tempname()
    vim.fn.mkdir(directory .. '/images', 'p')
    directory = vim.uv.fs_realpath(directory) or directory
    vim.fn.writefile({ 'png' }, directory .. '/images/' .. IMAGE_NAME)
    vim.cmd.edit(directory .. '/README.md')
    buf = vim.api.nvim_get_current_buf()
  end)

  spec.after_each(function()
    vim.cmd 'bwipeout!'
    vim.fn.delete(directory, 'rf')
  end)

  spec.it('resolves a path relative to the document', function()
    local source = image_source.resolve(buf, 'images/cat%20image.png')
    expect.equal(
      source and source.path,
      vim.fs.normalize(directory .. '/images/' .. IMAGE_NAME),
      'path'
    )
  end)

  spec.it(
    'drops angle brackets and a fragment',
    function()
      expect.truthy(
        image_source.resolve(buf, '<images/cat image.png#gh-dark-mode-only>'),
        'resolved'
      )
    end
  )

  spec.it('does not resolve remote or data urls', function()
    expect.is_nil(
      image_source.resolve(buf, 'https://example.com/cat.png'),
      'https'
    )
    expect.is_nil(
      image_source.resolve(buf, 'data:image/png;base64,AAAA'),
      'data'
    )
  end)

  spec.it('tells an image meant for the other theme', function()
    local background = vim.o.background
    vim.o.background = 'dark'
    expect.truthy(
      image_source.is_for_other_theme 'card.svg#gh-light-mode-only',
      'light image on dark'
    )
    expect.falsy(
      image_source.is_for_other_theme 'card.svg#gh-dark-mode-only',
      'dark image on dark'
    )
    expect.falsy(image_source.is_for_other_theme 'card.svg', 'no fragment')
    vim.o.background = 'light'
    expect.truthy(
      image_source.is_for_other_theme 'card.svg#gh-dark-mode-only',
      'dark image on light'
    )
    vim.o.background = background
  end)

  spec.it('reads the theme of a path in angle brackets', function()
    local background = vim.o.background
    vim.o.background = 'light'
    expect.truthy(
      image_source.is_for_other_theme '<logo.png#gh-dark-mode-only>',
      'dark image on light'
    )
    expect.falsy(
      image_source.is_for_other_theme ' <logo.png#gh-light-mode-only> ',
      'light image on light'
    )
    vim.o.background = background
  end)

  spec.it('resolves only extensions it has a reader for', function()
    vim.fn.writefile({ 'x' }, directory .. '/images/notes.txt')
    vim.fn.writefile({ 'x' }, directory .. '/images/logo.SVG')
    expect.is_nil(image_source.resolve(buf, 'images/notes.txt'), 'text file')
    local source = image_source.resolve(buf, 'images/logo.SVG')
    expect.equal(source and source.reader, 'rsvg', 'svg reader')
    expect.equal(
      (image_source.resolve(buf, 'images/' .. IMAGE_NAME) or {}).reader,
      'png',
      'png reader'
    )
  end)

  spec.it('gives a rewritten file a new version within the second', function()
    local path = directory .. '/images/' .. IMAGE_NAME
    local before = image_source.resolve(buf, 'images/' .. IMAGE_NAME)
    vim.fn.writefile({ 'a longer png' }, path)
    local after = image_source.resolve(buf, 'images/' .. IMAGE_NAME)
    expect.not_equal(
      after and after.version,
      before and before.version,
      'version'
    )
  end)

  spec.it('does not resolve a missing file or a directory', function()
    expect.is_nil(image_source.resolve(buf, 'images/dog.png'), 'missing')
    expect.is_nil(image_source.resolve(buf, 'images'), 'directory')
    expect.is_nil(image_source.resolve(buf, nil), 'no src')
  end)
end)
