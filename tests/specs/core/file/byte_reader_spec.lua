local byte_reader = require 'scaled_markdown.core.file.byte_reader'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'

local BYTES = '\1\2\3\4'

spec.describe('byte_reader', function()
  spec.it('reads integers in both byte orders', function()
    expect.equal(byte_reader.read_byte(BYTES, 1), 2, 'byte')
    expect.equal(byte_reader.read_big_endian(BYTES, 0, 4), 16909060, 'big')
    expect.equal(
      byte_reader.read_little_endian(BYTES, 0, 4),
      67305985,
      'little'
    )
    expect.equal(byte_reader.read_little_endian(BYTES, 1, 2), 770, 'offset')
  end)

  spec.it('reads zero past the end of the data', function()
    expect.equal(byte_reader.read_byte(BYTES, 4), 0, 'byte')
    expect.equal(byte_reader.read_big_endian(BYTES, 3, 2), 1024, 'big')
    expect.equal(byte_reader.read_little_endian(BYTES, 3, 2), 4, 'little')
  end)
end)
