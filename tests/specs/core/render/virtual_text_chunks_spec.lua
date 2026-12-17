local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local virtual_text_chunks =
  require 'scaled_markdown.core.render.virtual_text_chunks'

spec.describe('virtual_text_chunks', function()
  spec.it('pads a line by the width it lacks', function()
    local chunks = { { 'ab', 'Title' } }
    virtual_text_chunks.append_padding(chunks, 3)
    expect.equal(#chunks, 2, 'one more chunk')
    expect.equal(virtual_text_chunks.measure_width(chunks), 5, 'width')
  end)

  spec.it('leaves a line that lacks nothing', function()
    for _, width in ipairs { 0, -2 } do
      local chunks = virtual_text_chunks.append_padding({}, width)
      expect.deep_equal(chunks, {}, tostring(width))
    end
  end)
end)
