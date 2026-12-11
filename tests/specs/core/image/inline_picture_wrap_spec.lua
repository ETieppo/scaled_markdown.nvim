local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local inline_picture_wrap =
  require 'scaled_markdown.core.image.inline_picture_wrap'
local spec = require 'harness.spec'

spec.describe('inline_picture_wrap', function()
  local change_count = 0

  spec.before_each(function()
    change_count = 0
    inline_picture_wrap.set_changed_listener(
      function() change_count = change_count + 1 end
    )
    buffer_factory.from_lines { 'a $x$ b $y$' }
    vim.wo.wrap = true
    vim.wo.signcolumn = 'no'
  end)

  spec.it('remembers a picture that a wrapped line splits', function()
    local win = vim.api.nvim_get_current_win()
    inline_picture_wrap.report_split(win, 0, 2)
    inline_picture_wrap.report_split(win, 0, 2)
    expect.truthy(inline_picture_wrap.is_split(win, 0, 2), 'reported')
    expect.falsy(inline_picture_wrap.is_split(win, 0, 8), 'other formula')
    expect.equal(change_count, 1, 'changes')
  end)

  spec.it('tries again once the line changes', function()
    local win = vim.api.nvim_get_current_win()
    inline_picture_wrap.report_split(win, 0, 2)
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { 'a $x$' })
    expect.falsy(inline_picture_wrap.is_split(win, 0, 2), 'changed line')
  end)

  spec.it('forgets a released buffer', function()
    local win = vim.api.nvim_get_current_win()
    inline_picture_wrap.report_split(win, 0, 2)
    inline_picture_wrap.release(vim.api.nvim_get_current_buf())
    expect.falsy(inline_picture_wrap.is_split(win, 0, 2), 'released')
  end)

  spec.it('tries again once the room for text changes', function()
    local win = vim.api.nvim_get_current_win()
    vim.wo[win].signcolumn = 'yes'
    inline_picture_wrap.report_split(win, 0, 2)
    vim.wo[win].signcolumn = 'no'
    expect.falsy(inline_picture_wrap.is_split(win, 0, 2), 'wider text area')
    vim.wo[win].signcolumn = 'yes'
    expect.truthy(inline_picture_wrap.is_split(win, 0, 2), 'as reported')
  end)

  spec.it('splits nothing while lines do not wrap', function()
    local win = vim.api.nvim_get_current_win()
    inline_picture_wrap.report_split(win, 0, 2)
    vim.wo[win].wrap = false
    expect.falsy(inline_picture_wrap.is_split(win, 0, 2), 'no wrap')
  end)

  spec.it('answers for every window that shows the buffer', function()
    local wide_win = vim.api.nvim_get_current_win()
    vim.cmd.vsplit()
    local narrow_win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_width(narrow_win, 20)
    inline_picture_wrap.report_split(narrow_win, 0, 2)
    expect.truthy(inline_picture_wrap.is_split(wide_win, 0, 2), 'wide window')
    vim.api.nvim_win_close(narrow_win, true)
    expect.falsy(inline_picture_wrap.is_split(wide_win, 0, 2), 'closed')
  end)
end)
