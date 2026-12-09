local buffer_factory = require 'helpers.buffer_factory'
local concealed_columns =
  require 'scaled_markdown.core.render.concealed_columns'
local expect = require 'harness.assertions'
local inline_image_locator =
  require 'scaled_markdown.core.render.inline_image_locator'
local inline_picture_wrap =
  require 'scaled_markdown.core.image.inline_picture_wrap'
local spec = require 'harness.spec'

local NAMESPACE = vim.api.nvim_create_namespace 'inline_image_locator_spec'
local PLACEHOLDER = '###'
local COLUMNS = #PLACEHOLDER
local LAST_PRIORITY = 65535
local LOCATE_KEY = '<Plug>(inline-image-locator-spec)'

---@param col integer
local function reserve(col)
  vim.api.nvim_buf_set_extmark(0, NAMESPACE, 0, col, {
    virt_text = { { PLACEHOLDER } },
    virt_text_pos = 'inline',
    priority = LAST_PRIORITY,
  })
end

---@param row integer
---@param col integer
---@return integer? top
---@return integer? left
local function locate(row, col)
  local win = vim.api.nvim_get_current_win()
  return inline_image_locator.locate(
    win,
    { row = row, col = col, image_id = 1, is_inline = true },
    {
      top = 1,
      left = 1,
      bottom = vim.api.nvim_win_get_height(win),
      right = vim.api.nvim_win_get_width(win),
    },
    COLUMNS,
    concealed_columns.counter(win)
  )
end

spec.describe('inline_image_locator', function()
  spec.before_each(function()
    local buf = buffer_factory.from_lines { 'ab$x$ c', 'next' }
    vim.treesitter.stop(buf)
    vim.wo.wrap = true
    vim.wo.conceallevel = 2
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
  end)

  spec.it('finds the cells reserved for a picture', function()
    reserve(2)
    local top, left = locate(0, 2)
    expect.equal(top, 1, 'row')
    expect.equal(left, 3, 'column')
  end)

  spec.it('finds the same cells while a command or text is typed', function()
    reserve(2)
    ---@type table<string, integer?>
    local left_by_mode = {}
    vim.keymap.set({ 'c', 'i' }, LOCATE_KEY, function()
      local _, left = locate(0, 2)
      left_by_mode[vim.api.nvim_get_mode().mode] = left
    end, { buffer = true })
    for _, key in ipairs { ':', 'i' } do
      local keys = vim.keycode(key .. LOCATE_KEY .. '<Esc>')
      vim.api.nvim_feedkeys(keys, 'xm', false)
    end
    expect.deep_equal(left_by_mode, { c = 3, i = 3 }, 'columns')
  end)

  spec.it('steps over other text added on the same column', function()
    reserve(2)
    vim.api.nvim_buf_set_extmark(0, NAMESPACE, 0, 2, {
      virt_text = { { '.....' } },
      virt_text_pos = 'inline',
    })
    local _, left = locate(0, 2)
    expect.equal(left, 8, 'column')
  end)

  spec.it('moves left by the text hidden before it', function()
    reserve(2)
    vim.api.nvim_buf_set_extmark(0, NAMESPACE, 0, 0, {
      end_col = 2,
      conceal = '',
    })
    local _, left = locate(0, 2)
    expect.equal(left, 1, 'column')
  end)

  spec.it('reports a picture that a wrapped line splits', function()
    local win = vim.api.nvim_get_current_win()
    local col = vim.api.nvim_win_get_width(win) - 1
    vim.api.nvim_buf_set_lines(0, 0, 1, false, { ('a'):rep(col) .. '$x$' })
    reserve(col)
    expect.is_nil(locate(0, col), 'not placed')
    expect.truthy(inline_picture_wrap.is_split(win, 0, col), 'reported')
  end)

  spec.it('finds nothing on a line that is not on screen', function()
    ---@type string[]
    local lines = {}
    for index = 1, 3 * vim.o.lines do
      lines[index] = 'line'
    end
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    expect.is_nil(locate(#lines - 1, 0), 'not placed')
  end)
end)
