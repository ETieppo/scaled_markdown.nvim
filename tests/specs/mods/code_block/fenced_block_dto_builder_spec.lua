local expect = require 'harness.assertions'
local fenced_block_dto_builder =
  require 'scaled_markdown.mods.code_block.fenced_block_dto_builder'
local spec = require 'harness.spec'

---@param lines string[]
---@param code_block_dto table<string, any>
---@return FencedBlockProps?
local function build(lines, code_block_dto)
  return fenced_block_dto_builder.build(
    vim.tbl_extend('force', {
      language = 'math',
      left_col = 0,
      opening_fence_row = 0,
      first_content_row = 1,
      last_content_row = #lines - 2,
      closing_fence_row = #lines - 1,
    }, code_block_dto),
    function(row) return lines[row + 1] or '' end
  )
end

spec.describe('fenced_block_dto_builder', function()
  spec.it('describes a closed fence and what it holds', function()
    local fenced_block_dto = build({ '```math', 'x^2 +', '  y^2', '```' }, {})
    assert(fenced_block_dto)
    expect.equal(fenced_block_dto.language, 'math', 'language')
    expect.equal(fenced_block_dto.first_row, 0, 'opening fence')
    expect.equal(fenced_block_dto.last_row, 3, 'closing fence')
    expect.equal(fenced_block_dto.first_content_row, 1, 'first content row')
    expect.equal(fenced_block_dto.last_content_row, 2, 'last content row')
    expect.equal(fenced_block_dto.prefix, '', 'what comes before the fence')
    expect.equal(fenced_block_dto.read_text(), 'x^2 +\n  y^2', 'text')
    expect.equal(fenced_block_dto.content_col(2), 0, 'content column')
  end)

  spec.it('leaves the markers of a quote and a list out of the text', function()
    local fenced_block_dto = build(
      { '> ```math', '> x^2', '>', '>   y^2', '> ```' },
      { left_col = 2 }
    )
    assert(fenced_block_dto)
    expect.equal(fenced_block_dto.prefix, '> ', 'what comes before the fence')
    expect.equal(fenced_block_dto.read_text(), 'x^2\n\n  y^2', 'text')
    expect.equal(fenced_block_dto.content_col(1), 2, 'after the marker')
    expect.equal(fenced_block_dto.content_col(2), 1, 'a row that ends early')
    local indented = build(
      { '  ```math', '  x^2', ' y', '  ```' },
      { left_col = 2 }
    )
    assert(indented)
    expect.equal(indented.read_text(), 'x^2\ny', 'indented text')
    expect.equal(indented.content_col(2), 1, 'a row indented less')
  end)

  spec.it('describes nothing for a fence that is open or empty', function()
    local line_at = function() return '' end
    ---@type table<string, any>
    local open_block = {
      language = 'math',
      left_col = 0,
      opening_fence_row = 0,
      first_content_row = 1,
      last_content_row = 1,
    }
    ---@type table<string, any>
    local unopened_block = {
      language = 'math',
      left_col = 0,
      first_content_row = 0,
      last_content_row = 0,
      closing_fence_row = 1,
    }
    ---@type table<string, FencedBlockProps?>
    local blocks_by_case = {
      ['no closing fence'] = fenced_block_dto_builder.build(
        open_block --[[@as CodeBlockProps]],
        line_at
      ),
      ['no opening fence'] = fenced_block_dto_builder.build(
        unopened_block --[[@as CodeBlockProps]],
        line_at
      ),
      ['nothing inside'] = build({ '```math', '```' }, {}),
    }
    expect.deep_equal(blocks_by_case, {}, 'blocks')
  end)
end)
