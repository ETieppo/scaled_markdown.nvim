local expect = require 'harness.assertions'
local pannable_block = require 'scaled_markdown.core.window.pannable_block'
local spec = require 'harness.spec'

local BUF = 1
---@type PannableBlockProps
local BLOCK = { key = 'block', first_row = 3, last_row = 5, keys = {} }

spec.describe('pannable_block', function()
  spec.before_each(function() pannable_block.clear(BUF) end)

  spec.it('finds the block on each of its rows', function()
    pannable_block.register(BUF, BLOCK)
    for row = BLOCK.first_row, BLOCK.last_row do
      expect.equal(pannable_block.find(BUF, row), BLOCK, 'row ' .. row)
    end
    expect.is_nil(pannable_block.find(BUF, BLOCK.first_row - 1), 'above')
    expect.is_nil(pannable_block.find(BUF, BLOCK.last_row + 1), 'below')
  end)

  spec.it('forgets the blocks of a buffer when cleared', function()
    pannable_block.register(BUF, BLOCK)
    pannable_block.clear(BUF)
    expect.is_nil(pannable_block.find(BUF, BLOCK.first_row), 'cleared')
  end)
end)
