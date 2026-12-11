local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local picture_scroll = require 'scaled_markdown.core.image.picture_scroll'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local LINE_COUNT = 80
local PICTURE_ROW = 11
local WINDOW_MARGIN_ROWS = 4
local MAX_ROWS_PER_KEY = 3

---@return integer
local function show_picture()
  ---@type string[]
  local lines = {}
  for index = 1, LINE_COUNT do
    lines[index] = 'line ' .. index
  end
  local buf = buffer_factory.from_lines(lines)
  ---@type [string, string][][]
  local virt_lines = {}
  for index = 1, vim.api.nvim_win_get_height(0) - WINDOW_MARGIN_ROWS do
    virt_lines[index] = { { '', 'Normal' } }
  end
  vim.api.nvim_buf_set_extmark(
    buf,
    vim.api.nvim_create_namespace '',
    PICTURE_ROW,
    0,
    { virt_lines = virt_lines }
  )
  image_placement_registry.add(buf, {
    row = PICTURE_ROW,
    col = 0,
    image_id = 1,
    picture = {
      source = { path = 'picture.png', reader = 'png', version = '1' },
    },
  })
  picture_scroll.update(buf)
  return buf
end

---@return integer
local function rows_above_view()
  local view = vim.fn.winsaveview()
  local top_row = view.topline - 1
  local height =
    vim.api.nvim_win_text_height(0, { start_row = 0, end_row = top_row })
  local top_text =
    vim.api.nvim_win_text_height(0, { start_row = top_row, end_row = top_row })
  return height.all - (top_text.all - top_text.fill) - view.topfill
end

---@param key string
local function press(key)
  vim.api.nvim_feedkeys(vim.keycode(key), 'x', false)
  vim.cmd.redraw()
end

---@param key string
---@param target_line integer
local function press_until(key, target_line)
  for _ = 1, LINE_COUNT * 2 do
    if vim.fn.line '.' == target_line then return end
    local rows_before = rows_above_view()
    press(key)
    expect.at_least(
      MAX_ROWS_PER_KEY,
      math.abs(rows_above_view() - rows_before),
      'rows scrolled by one key'
    )
  end
  expect.equal(vim.fn.line '.', target_line, 'line reached')
end

spec.describe('picture_scroll', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    vim.cmd.only()
    vim.o.scrolloff = 0
  end)

  spec.after_each(function() vim.o.scrolloff = 0 end)

  for _, scrolloff in ipairs { 0, 5, 10 } do
    spec.it(
      ('scrolls past a tall picture with scrolloff %d'):format(scrolloff),
      function()
        vim.o.scrolloff = scrolloff
        show_picture()
        press_until('j', PICTURE_ROW + 20)
        press_until('k', 1)
      end
    )
  end

  spec.it('tries few views with a scrolloff taller than the window', function()
    vim.o.scrolloff = 999
    show_picture()
    local tried_views = stub.spy(vim.fn, 'winrestview')
    local key_count = 40
    for _ = 1, key_count do
      press 'j'
    end
    expect.at_least(
      key_count * vim.o.lines * MAX_ROWS_PER_KEY,
      #tried_views,
      'views tried'
    )
  end)

  spec.it(
    'keeps scrolloff off while giving it back moves the cursor',
    function()
      vim.o.scrolloff = 10
      local buf = show_picture()
      local win = vim.api.nvim_get_current_win()
      for _ = 1, LINE_COUNT do
        if vim.wo[win].scrolloff < 10 then break end
        press 'j'
      end
      expect.at_least(9, vim.wo[win].scrolloff, 'scrolloff lowered for a line')
      local target = vim.fn.line '.' - 1
      local real_line = vim.fn.line
      stub.replace(vim.fn, 'line', function(expression)
        if expression == 'w$' and vim.wo[win].scrolloff > 0 then
          vim.api.nvim_win_set_cursor(win, { LINE_COUNT, 0 })
        end
        return real_line(expression)
      end)
      vim.api.nvim_win_set_cursor(win, { target, 0 })
      picture_scroll.on_cursor_moved(buf)
      expect.equal(real_line '.', target, 'line')
      expect.equal(vim.wo[win].scrolloff, 0, 'scrolloff off while it stays')
      stub.restore_all()
      vim.api.nvim_win_set_cursor(win, { 1, 0 })
      picture_scroll.on_cursor_moved(buf)
      expect.equal(vim.wo[win].scrolloff, 10, 'scrolloff back after leaving')
    end
  )

  spec.it('moves the cursor for a hidden row and keeps scrolloff', function()
    vim.o.scrolloff = 5
    show_picture()
    picture_scroll.move_cursor(vim.api.nvim_get_current_win(), PICTURE_ROW + 1)
    expect.equal(vim.fn.line '.', PICTURE_ROW + 1, 'line')
    expect.equal(vim.wo.scrolloff, 5, 'scrolloff')
  end)

  spec.it('holds the line when neovim would move the cursor off it', function()
    vim.o.scrolloff = 5
    local buf = show_picture()
    local win = vim.api.nvim_get_current_win()
    local target = PICTURE_ROW + 1
    local real_restore = vim.fn.winrestview
    stub.replace(vim.fn, 'winrestview', function(view)
      real_restore(view)
      if vim.wo[win].scrolloff > 0 then
        vim.api.nvim_win_set_cursor(win, { LINE_COUNT, 0 })
      end
    end)
    picture_scroll.move_cursor(win, target)
    expect.equal(vim.fn.line '.', target, 'line')
    expect.equal(vim.wo[win].scrolloff, 0, 'scrolloff off while it stays')
    stub.restore_all()
    vim.api.nvim_win_set_cursor(win, { 1, 0 })
    picture_scroll.on_cursor_moved(buf)
    expect.equal(vim.wo[win].scrolloff, 5, 'scrolloff back after leaving')
  end)

  spec.it('gives scrolloff back once another motion moves', function()
    vim.o.scrolloff = 5
    local buf = show_picture()
    press_until('j', PICTURE_ROW + 2)
    vim.api.nvim_win_set_cursor(0, { LINE_COUNT, 0 })
    picture_scroll.on_cursor_moved(buf)
    expect.equal(vim.wo.scrolloff, 5, 'scrolloff')
  end)

  spec.it('leaves a count to neovim', function()
    show_picture()
    press '20j'
    expect.equal(vim.fn.line '.', 21, 'line')
  end)

  spec.it('leaves a key that is already mapped', function()
    vim.keymap.set('n', 'j', 'gj')
    show_picture()
    expect.equal(vim.fn.maparg('j', 'n'), 'gj', 'mapping')
    vim.keymap.del('n', 'j')
  end)

  spec.it('maps nothing without pictures or when it is off', function()
    buffer_factory.from_lines { 'text' }
    picture_scroll.update(0)
    expect.equal(vim.fn.maparg('j', 'n'), '', 'no pictures')
    plugin_session.start {
      renderer = 'plain',
      enabled = false,
      images = { smooth_scroll = false },
    }
    show_picture()
    expect.equal(vim.fn.maparg('j', 'n', false, true).desc, nil, 'off')
  end)

  spec.it('unmaps its keys when released', function()
    local buf = show_picture()
    picture_scroll.release(buf)
    expect.equal(vim.fn.maparg('j', 'n', false, true).desc, nil, 'released')
  end)
end)
