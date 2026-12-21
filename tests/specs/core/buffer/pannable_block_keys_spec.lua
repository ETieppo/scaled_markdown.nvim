local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local pannable_block = require 'scaled_markdown.core.window.pannable_block'
local pannable_block_keys =
  require 'scaled_markdown.core.buffer.pannable_block_keys'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local KEY = 'code_block:1'
local FIRST_ROW = 1
local LAST_ROW = 2
local OUTSIDE_ROW = 0
local MAX_OFFSET = picture_pan.STEP_COLUMNS * 3

---@param buf integer
---@param row integer
local function move_to(buf, row)
  vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
  pannable_block_keys.update(buf)
end

---@param key string
local function press(key) vim.api.nvim_feedkeys(vim.keycode(key), 'xt', false) end

---@param key string
---@return boolean
local function is_mapped(key)
  return vim.fn.maparg(key, 'n', false, true).buffer == 1
end

---@param max_offset integer
---@return integer
local function open_block(max_offset)
  local buf = buffer_factory.from_lines { 'text', 'one', 'two', 'text' }
  pannable_block.register(
    buf,
    { key = KEY, first_row = FIRST_ROW, last_row = LAST_ROW }
  )
  picture_pan.resolve(buf, KEY, max_offset)
  return buf
end

spec.describe('pannable_block_keys', function()
  spec.before_each(function() plugin_session.start { renderer = 'plain' } end)

  spec.it('pans the whole block from any of its rows', function()
    local buf = open_block(MAX_OFFSET)
    move_to(buf, LAST_ROW)
    press '2l'
    expect.equal(
      picture_pan.resolve(buf, KEY, MAX_OFFSET),
      picture_pan.STEP_COLUMNS * 2,
      'after 2l'
    )
    move_to(buf, FIRST_ROW)
    press 'h'
    expect.equal(
      picture_pan.resolve(buf, KEY, MAX_OFFSET),
      picture_pan.STEP_COLUMNS,
      'after h'
    )
    pannable_block_keys.release(buf)
  end)

  spec.it('leaves h and l alone outside the block', function()
    local buf = open_block(MAX_OFFSET)
    move_to(buf, FIRST_ROW)
    expect.truthy(is_mapped 'l', 'mapped in the block')
    move_to(buf, OUTSIDE_ROW)
    expect.falsy(is_mapped 'l', 'not mapped outside')
    expect.falsy(is_mapped 'h', 'not mapped outside')
  end)

  spec.it('leaves h and l alone in a block that fits', function()
    local buf = open_block(0)
    move_to(buf, FIRST_ROW)
    expect.falsy(is_mapped 'l', 'not mapped')
  end)
end)
