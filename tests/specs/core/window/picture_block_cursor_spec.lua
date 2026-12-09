local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local picture_block_cursor =
  require 'scaled_markdown.core.window.picture_block_cursor'
local spec = require 'harness.spec'

local HIDDEN_FROM_ROW = 2
local PICTURE_ROW = 5

---@param hidden_from_row? integer
---@param hidden_until_row? integer
---@param line_count? integer
---@return integer
local function open_block(hidden_from_row, hidden_until_row, line_count)
  ---@type string[]
  local lines = {}
  for index = 1, line_count or 9 do
    lines[index] = 'line ' .. index
  end
  local buf = buffer_factory.from_lines(lines)
  image_placement_registry.add(buf, {
    row = PICTURE_ROW,
    col = 0,
    image_id = 1,
    hidden_from_row = hidden_from_row or HIDDEN_FROM_ROW,
    hidden_until_row = hidden_until_row,
  })
  picture_block_cursor.release(vim.api.nvim_get_current_win())
  return buf
end

---@param buf integer
---@param row integer
---@return integer
local function move_to(buf, row)
  vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
  picture_block_cursor.on_cursor_moved(buf)
  return vim.api.nvim_win_get_cursor(0)[1] - 1
end

spec.describe('picture_block_cursor', function()
  spec.it('steps from above the block onto the picture', function()
    local buf = open_block()
    expect.equal(move_to(buf, HIDDEN_FROM_ROW - 1), 1, 'above')
    expect.equal(move_to(buf, HIDDEN_FROM_ROW), PICTURE_ROW, 'onto the picture')
    expect.equal(move_to(buf, PICTURE_ROW + 1), PICTURE_ROW + 1, 'below')
    image_placement_registry.clear(buf)
  end)

  spec.it('steps from the picture to the row above the block', function()
    local buf = open_block()
    move_to(buf, PICTURE_ROW + 1)
    expect.equal(move_to(buf, PICTURE_ROW), PICTURE_ROW, 'onto the picture')
    expect.equal(
      move_to(buf, PICTURE_ROW - 1),
      HIDDEN_FROM_ROW - 1,
      'above the block'
    )
    image_placement_registry.clear(buf)
  end)

  spec.it('lands on the picture after a jump into the block', function()
    local buf = open_block()
    move_to(buf, 8)
    expect.equal(move_to(buf, 3), PICTURE_ROW, 'from below')
    move_to(buf, 0)
    expect.equal(move_to(buf, 4), PICTURE_ROW, 'from above')
    image_placement_registry.clear(buf)
  end)

  spec.it('stays on the picture of a block that starts the buffer', function()
    local buf = open_block(0)
    move_to(buf, PICTURE_ROW)
    expect.equal(move_to(buf, PICTURE_ROW - 1), PICTURE_ROW, 'no row above')
    image_placement_registry.clear(buf)
  end)

  spec.it('steps from the picture over the rows hidden below it', function()
    local buf = open_block(nil, PICTURE_ROW + 2)
    move_to(buf, PICTURE_ROW)
    expect.equal(move_to(buf, PICTURE_ROW + 1), PICTURE_ROW + 3, 'below')
    expect.equal(move_to(buf, PICTURE_ROW + 2), PICTURE_ROW, 'coming back up')
    move_to(buf, 0)
    expect.equal(move_to(buf, PICTURE_ROW + 1), PICTURE_ROW, 'after a jump')
    image_placement_registry.clear(buf)
  end)

  spec.it('stays on the picture of a block that ends the buffer', function()
    local buf = open_block(nil, PICTURE_ROW + 1, PICTURE_ROW + 2)
    move_to(buf, PICTURE_ROW)
    expect.equal(move_to(buf, PICTURE_ROW + 1), PICTURE_ROW, 'no row below')
    image_placement_registry.clear(buf)
  end)

  spec.it('leaves the cursor alone outside normal mode', function()
    local buf = open_block()
    move_to(buf, 0)
    vim.cmd 'normal! V'
    expect.equal(move_to(buf, 3), 3, 'selecting')
    vim.cmd 'normal! \27'
    image_placement_registry.clear(buf)
  end)

  spec.it('leaves rows that no block hides alone', function()
    local buf = open_block()
    image_placement_registry.clear(buf)
    image_placement_registry.add(
      buf,
      { row = PICTURE_ROW, col = 0, image_id = 1 }
    )
    expect.equal(move_to(buf, 3), 3, 'plain picture')
    image_placement_registry.clear(buf)
  end)
end)
