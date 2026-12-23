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
---@type PanKeysProps
local KEYS = { pan_left = 'zh', pan_right = 'zl' }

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
---@param keys? PanKeysProps
---@return integer
local function open_block(max_offset, keys)
  local buf = buffer_factory.from_lines { 'text', 'one', 'two', 'text' }
  pannable_block.register(buf, {
    key = KEY,
    first_row = FIRST_ROW,
    last_row = LAST_ROW,
    keys = keys or KEYS,
  })
  picture_pan.resolve(buf, KEY, max_offset)
  return buf
end

spec.describe('pannable_block_keys', function()
  spec.before_each(function() plugin_session.start { renderer = 'plain' } end)

  spec.it('pans the whole block from any of its rows', function()
    local buf = open_block(MAX_OFFSET)
    move_to(buf, LAST_ROW)
    press '2zl'
    expect.equal(
      picture_pan.resolve(buf, KEY, MAX_OFFSET),
      picture_pan.STEP_COLUMNS * 2,
      'after 2zl'
    )
    move_to(buf, FIRST_ROW)
    press 'zh'
    expect.equal(
      picture_pan.resolve(buf, KEY, MAX_OFFSET),
      picture_pan.STEP_COLUMNS,
      'after zh'
    )
    pannable_block_keys.release(buf)
  end)

  spec.it('maps the keys only inside the block', function()
    local buf = open_block(MAX_OFFSET)
    move_to(buf, FIRST_ROW)
    expect.truthy(is_mapped 'zl', 'mapped in the block')
    expect.truthy(is_mapped 'zh', 'mapped in the block')
    move_to(buf, OUTSIDE_ROW)
    expect.falsy(is_mapped 'zl', 'not mapped outside')
    expect.falsy(is_mapped 'zh', 'not mapped outside')
  end)

  spec.it('leaves the picture keys alone in a block', function()
    local buf = open_block(MAX_OFFSET)
    move_to(buf, FIRST_ROW)
    expect.falsy(is_mapped 'h', 'h')
    expect.falsy(is_mapped 'l', 'l')
    pannable_block_keys.release(buf)
  end)

  spec.it('maps the keys of the block and skips one turned off', function()
    local buf = open_block(MAX_OFFSET, { pan_left = false, pan_right = 'L' })
    move_to(buf, FIRST_ROW)
    expect.truthy(is_mapped 'L', 'own key')
    expect.falsy(is_mapped 'zh', 'turned off')
    expect.falsy(is_mapped 'zl', 'replaced')
    pannable_block_keys.release(buf)
  end)

  spec.it('maps nothing in a block that fits', function()
    local buf = open_block(0)
    move_to(buf, FIRST_ROW)
    expect.falsy(is_mapped 'zl', 'not mapped')
  end)
end)
