local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local png_size = require 'scaled_markdown.core.image.png_size'
local spec = require 'harness.spec'

spec.describe('png_size', function()
  spec.it('reads the size from the header', function()
    local path = vim.fn.tempname() .. '.png'
    generated_cache_folder.write_png(path, 1568, 356)
    local width, height = png_size.read(path)
    expect.equal(width, 1568, 'width')
    expect.equal(height, 356, 'height')
  end)

  spec.it('reads nothing from a file that is not a PNG', function()
    local path = vim.fn.tempname()
    vim.fn.writefile({ 'not a picture, but longer than a header' }, path)
    expect.is_nil(png_size.read(path), 'text file')
    expect.is_nil(png_size.read(path .. '.missing'), 'missing file')
  end)
end)
