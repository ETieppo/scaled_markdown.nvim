local expect = require 'harness.assertions'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local spec = require 'harness.spec'

local BINARY_CONTENT = 'a\r\n\0b\n'

---@type string
local directory

---@param name string
---@param content string
local function write(name, content)
  local file = assert(io.open(vim.fs.joinpath(directory, name), 'wb'))
  file:write(content)
  file:close()
end

spec.describe('file_reader', function()
  spec.before_each(function()
    directory = vim.fn.tempname()
    vim.fn.mkdir(directory, 'p')
  end)

  spec.after_each(function() vim.fn.delete(directory, 'rf') end)

  spec.it('reads a file byte for byte', function()
    write('data', BINARY_CONTENT)
    expect.equal(
      file_reader.read(vim.fs.joinpath(directory, 'data')),
      BINARY_CONTENT,
      'content'
    )
  end)

  spec.it(
    'reads nothing from a missing file',
    function()
      expect.is_nil(
        file_reader.read(vim.fs.joinpath(directory, 'missing')),
        'content'
      )
    end
  )

  spec.it('lists the matching files of a directory in order', function()
    for _, name in ipairs { 'b-2.six', 'b-1.six', 'a.txt' } do
      write(name, '')
    end
    expect.deep_equal(file_reader.list_sorted(directory, '%.six$'), {
      vim.fs.joinpath(directory, 'b-1.six'),
      vim.fs.joinpath(directory, 'b-2.six'),
    }, 'paths')
  end)
end)
