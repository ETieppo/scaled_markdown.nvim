local buffer_factory = require 'helpers.buffer_factory'
local cursor_keys = require 'scaled_markdown.core.buffer.cursor_keys'
local expect = require 'harness.assertions'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local link_opener = require 'scaled_markdown.core.link.link_opener'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local FOLLOW_DESCRIPTION = 'Follow the link under the cursor'

---@return string[]
local function record_follows()
  ---@type string[]
  local followed = {}
  stub.replace(
    link_opener,
    'follow',
    function(_, destination) followed[#followed + 1] = destination end
  )
  return followed
end

---@param buf integer
---@param row integer
---@param col integer
local function move_to(buf, row, col)
  vim.api.nvim_win_set_cursor(0, { row + 1, col })
  cursor_keys.update(buf)
end

---@return string?
local function enter_description()
  return vim.fn.maparg('<CR>', 'n', false, true).desc
end

spec.describe('link_keys', function()
  spec.before_each(function() plugin_session.start { renderer = 'plain' } end)

  spec.it('follows the link under the cursor with enter', function()
    local followed = record_follows()
    local buf = buffer_factory.from_lines { 'plain', 'see [docs](guide.md)' }
    move_to(buf, 1, 6)
    expect.equal(enter_description(), FOLLOW_DESCRIPTION, 'mapped on a link')
    vim.api.nvim_feedkeys(vim.keycode '<CR>', 'xt', false)
    expect.deep_equal(followed, { 'guide.md' }, 'followed')
    move_to(buf, 0, 0)
    expect.is_nil(enter_description(), 'released off the link')
    cursor_keys.release(buf)
  end)

  spec.it('gives enter back to the user mapping it replaced', function()
    local buf = buffer_factory.from_lines { 'plain', '[docs](guide.md)' }
    vim.keymap.set('n', '<CR>', '<Nop>', { buffer = buf, desc = 'mine' })
    move_to(buf, 1, 1)
    expect.equal(enter_description(), FOLLOW_DESCRIPTION, 'link')
    move_to(buf, 0, 0)
    expect.equal(enter_description(), 'mine', 'restored')
    cursor_keys.release(buf)
  end)

  spec.it('leaves the row of a picture to the picture keys', function()
    local buf = buffer_factory.from_lines { 'plain', '![cat](cat.png)' }
    image_placement_registry.add(buf, {
      row = 1,
      col = 0,
      image_id = 3,
      picture = {
        source = { path = '/cat.png', reader = 'png', version = '1' },
      },
    })
    move_to(buf, 1, 2)
    expect.equal(
      enter_description(),
      'Open the picture with the system viewer',
      'picture key'
    )
    move_to(buf, 0, 0)
    expect.is_nil(enter_description(), 'nothing left behind')
    cursor_keys.release(buf)
  end)

  spec.it('follows the link around a picture, keeping the rest', function()
    local followed = record_follows()
    local buf = buffer_factory.from_lines {
      'plain',
      '[![build](badge.svg)](https://ci.example)',
    }
    image_placement_registry.add(buf, {
      row = 1,
      col = 0,
      image_id = 4,
      picture = {
        source = { path = '/badge.svg', reader = 'svg', version = '1' },
      },
    })
    move_to(buf, 1, 3)
    expect.equal(enter_description(), FOLLOW_DESCRIPTION, 'link wins enter')
    expect.equal(
      vim.fn.maparg('f', 'n', false, true).buffer,
      1,
      'full screen stays'
    )
    vim.api.nvim_feedkeys(vim.keycode '<CR>', 'xt', false)
    expect.deep_equal(followed, { 'https://ci.example' }, 'followed')
    move_to(buf, 0, 0)
    expect.is_nil(enter_description(), 'nothing left behind')
    cursor_keys.release(buf)
  end)

  spec.it('can be turned off', function()
    plugin_session.start {
      renderer = 'plain',
      links = { keys = { follow = false } },
    }
    local buf = buffer_factory.from_lines { '[docs](guide.md)' }
    move_to(buf, 0, 1)
    expect.is_nil(enter_description(), 'not mapped')
  end)
end)
