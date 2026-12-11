local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local picture_band = require 'scaled_markdown.core.image.picture_band'
local spec = require 'harness.spec'

local PICTURE_ROW = 1

spec.describe('picture_band', function()
  ---@type integer
  local win

  spec.before_each(function()
    buffer_factory.from_lines { 'a', '![cat](cat.png)', 'b' }
    win = vim.api.nvim_get_current_win()
    vim.wo[win].cursorline = true
    vim.wo[win].cursorlineopt = 'both'
    vim.api.nvim_win_set_cursor(win, { PICTURE_ROW + 1, 0 })
  end)

  spec.it('is on for the line the cursor line band is on', function()
    expect.truthy(picture_band.is_on(win, PICTURE_ROW), 'the cursor line')
    expect.falsy(picture_band.is_on(win, PICTURE_ROW + 1), 'another line')
    vim.wo[win].cursorlineopt = 'screenline'
    expect.truthy(picture_band.is_on(win, PICTURE_ROW), 'screen line')
  end)

  spec.it('is off when the window shows no band', function()
    vim.wo[win].cursorlineopt = 'number'
    expect.falsy(picture_band.is_on(win, PICTURE_ROW), 'number only')
    vim.wo[win].cursorlineopt = 'both'
    vim.wo[win].cursorline = false
    expect.falsy(picture_band.is_on(win, PICTURE_ROW), 'no cursor line')
  end)

  spec.it('leaves the cells under the picture as they were', function()
    local line = picture_band.build_line(win, { { '  ', 'Normal' } }, 12)
    expect.deep_equal(line[1], { '  ', 'Normal' }, 'prefix kept')
    expect.deep_equal(line[2], { string.rep(' ', 12), '' }, 'under the picture')
    expect.equal(line[3][2], 'CursorLine', 'band beside it')
    expect.equal(#line[3][1], vim.api.nvim_win_get_width(win), 'to the edge')
  end)
end)
