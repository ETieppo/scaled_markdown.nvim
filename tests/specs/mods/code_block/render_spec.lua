local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local conceal_reader = require 'helpers.conceal_reader'
local extmark_reader = require 'helpers.extmark_reader'
local pannable_block = require 'scaled_markdown.core.window.pannable_block'
local plugin_session = require 'helpers.plugin_session'
local picture_pan = require 'scaled_markdown.core.image.picture_pan'
local spec = require 'harness.spec'
local utf8_text = require 'scaled_markdown.core.text.utf8_text'

local MOD_NAME = 'code_block'
local QUOTE_MOD_NAME = 'quote'
---@type string[]
local QUOTED_FENCED_LINES = { '> ```lua', '> local a = 1', '> ```' }
---@type string[]
local FENCED_LINES = { '```lua', 'local a = 1', '```' }
---@type string[]
local INDENTED_LINES = { 'para', '', '    code one', '    code two' }
local MIN_WIDTH = 20
local EXTRA_CONTENT_WIDTH = 10
local HUGE_CONTENT_WIDTH = 500
local BORDERS_AND_PADDING_WIDTH = 4
local CONTENT_ROW = 1
local VERTICAL_BORDER = '│'
local LUA_ICON = '\u{E620} '
local DEFAULT_ICON = '\u{F121} '
local LONG_BLOCK_LINE_COUNT = 500
local SCROLLED_MAX_WIDTH = 14
local SCROLLED_SHOWN_WIDTH = SCROLLED_MAX_WIDTH - BORDERS_AND_PADDING_WIDTH
---@type string[]
local SCROLLED_LINES =
  { '```', 'abcdefghijklmnopqrst', 'ABCDEFGHIJKLMNOPQRST', '```' }

---@param lines string[]
---@param extra_config? table<string, any>
---@return integer
local function render(lines, extra_config)
  return plugin_session.render_only(
    MOD_NAME,
    lines,
    vim.tbl_extend('force', { min_width = MIN_WIDTH }, extra_config or {})
  )
end

---@param buf integer
---@param row integer
---@return string
local function overlay_text_on_row(buf, row)
  local entry = extmark_reader.find(buf, extmark_predicates.overlay_on_row(row))
  return entry and extmark_reader.virt_text_string(entry.details)
end

---@param buf integer
---@param predicate ExtmarkPredicateProps
---@return string
local function virtual_border_text(buf, predicate)
  local entry = extmark_reader.find(buf, predicate)
  return vim.trim(extmark_reader.virt_line_string(entry.details.virt_lines[1]))
end

---@param buf integer
---@return string
local function top_border_text(buf)
  return virtual_border_text(buf, extmark_predicates.virt_lines_above)
end

---@param buf integer
---@return string
local function bottom_border_text(buf)
  return virtual_border_text(buf, extmark_predicates.virt_lines_below)
end

---@param border_text string
---@return integer
local function border_width(border_text)
  return utf8_text.display_width(border_text)
end

spec.describe('code_block render', function()
  spec.it('turns the fences into a titled top and a bottom border', function()
    local buf = render(FENCED_LINES)
    expect.truthy(
      vim.startswith(top_border_text(buf), '╭─ ' .. LUA_ICON .. 'lua '),
      'top'
    )
    expect.truthy(vim.startswith(bottom_border_text(buf), '╰─'), 'bottom')
    expect.equal(border_width(top_border_text(buf)), MIN_WIDTH, 'top width')
    expect.equal(
      border_width(bottom_border_text(buf)),
      MIN_WIDTH,
      'bottom width'
    )
  end)

  spec.it('hides both fences so the borders replace them', function()
    local buf = render(FENCED_LINES)
    local hidden_rows = vim.tbl_map(
      ---@param entry ExtmarkEntryProps
      ---@return integer
      function(entry) return entry.row end,
      extmark_reader.find_all(
        buf,
        ---@param details vim.api.keyset.set_extmark
        ---@return boolean
        function(details) return details.conceal_lines ~= nil end
      )
    )
    expect.deep_equal(hidden_rows, { 0, 2 }, 'fence rows')
    local top = extmark_reader.find(buf, extmark_predicates.virt_lines_above)
    local bottom = extmark_reader.find(buf, extmark_predicates.virt_lines_below)
    expect.equal(top.row, CONTENT_ROW, 'top border above content')
    expect.equal(bottom.row, CONTENT_ROW, 'bottom border below content')
  end)

  spec.it(
    'draws the bottom border above a blank row after the block',
    function()
      local buf = render { '```lua', 'local a = 1', '```', '', 'text' }
      local borders =
        extmark_reader.find_all(buf, extmark_predicates.virt_lines_above)
      expect.is_nil(
        extmark_reader.find(buf, extmark_predicates.virt_lines_below),
        'no line between the content and the hidden fence'
      )
      expect.equal(borders[2].row, #FENCED_LINES, 'bottom border')
      expect.truthy(
        vim.startswith(
          extmark_reader.virt_line_string(borders[2].details.virt_lines[1]),
          '╰'
        ),
        'bottom line'
      )
    end
  )

  spec.it(
    'keeps the bottom border off a row of text after the block',
    function()
      local buf = render { '```lua', 'local a = 1', '```', 'text' }
      expect.equal(
        extmark_reader.find(buf, extmark_predicates.virt_lines_below).row,
        CONTENT_ROW,
        'bottom border below content'
      )
    end
  )

  spec.it('shows the default icon for unknown languages', function()
    local buf = render { '```brainfuck', '+', '```' }
    expect.truthy(
      vim.startswith(
        top_border_text(buf),
        '╭─ ' .. DEFAULT_ICON .. 'brainfuck '
      ),
      'default icon'
    )
  end)

  spec.it('matches language icons case-insensitively', function()
    local buf = render { '```Python', 'pass', '```' }
    expect.matches(top_border_text(buf), '\u{E606} Python', 'icon')
  end)

  spec.it('uses configured language icons', function()
    local buf = render(FENCED_LINES, { language_icons = { lua = '☾ ' } })
    expect.truthy(
      vim.startswith(top_border_text(buf), '╭─ ☾ lua '),
      'custom icon'
    )
  end)

  spec.it('keeps blocks without a language untitled', function()
    local buf = render { '```', 'plain', '```' }
    expect.truthy(vim.startswith(top_border_text(buf), '╭──'), 'no title')
  end)

  spec.it('adds side borders to every content row', function()
    local buf = render(FENCED_LINES)
    local spacer =
      extmark_reader.find(buf, extmark_predicates.inline_on_row(CONTENT_ROW))
    ---@type table<integer, string>
    local border_by_column = {}
    for _, entry in
      ipairs(extmark_reader.find_all(
        buf,
        ---@param details vim.api.keyset.set_extmark
        ---@param entry ExtmarkEntryProps
        ---@return boolean
        function(details, entry)
          return entry.row == CONTENT_ROW and details.virt_text_win_col ~= nil
        end
      ))
    do
      border_by_column[entry.details.virt_text_win_col] =
        entry.details.virt_text[1][1]
    end
    expect.equal(spacer.details.virt_text[1][1], ' ', 'left border spacer')
    expect.equal(spacer.details.virt_text[2][1], ' ', 'padding')
    expect.deep_equal(border_by_column, {
      [0] = VERTICAL_BORDER,
      [MIN_WIDTH - 1] = VERTICAL_BORDER,
    }, 'border columns')
  end)

  spec.it('grows the box to fit the widest content line', function()
    local long_line = string.rep('x', MIN_WIDTH + EXTRA_CONTENT_WIDTH)
    expect.equal(
      border_width(top_border_text(render { '```', long_line, '```' })),
      #long_line + BORDERS_AND_PADDING_WIDTH,
      'content plus borders'
    )
  end)

  spec.it('never exceeds the window text area', function()
    local buf = render { '```', string.rep('x', HUGE_CONTENT_WIDTH), '```' }
    expect.truthy(
      border_width(top_border_text(buf)) <= vim.api.nvim_win_get_width(0),
      'clamped to window'
    )
  end)

  spec.it('draws virtual borders around indented blocks', function()
    local buf = render(INDENTED_LINES)
    local above = extmark_reader.find(buf, extmark_predicates.virt_lines_above)
    local below = extmark_reader.find(buf, extmark_predicates.virt_lines_below)
    expect.equal(above.row, 2, 'top border above first row')
    expect.equal(below.row, 3, 'bottom border below last row')
    expect.matches(
      extmark_reader.virt_line_string(above.details.virt_lines[1]),
      '╭',
      'top'
    )
    expect.matches(
      extmark_reader.virt_line_string(below.details.virt_lines[1]),
      '╰',
      'bottom'
    )
  end)

  spec.it('continues the quote bar on borders inside quotes', function()
    plugin_session.start_with_mods { MOD_NAME, QUOTE_MOD_NAME }
    local buf = plugin_session.render_lines(QUOTED_FENCED_LINES)
    local bar = (
      plugin_session.mod_config(QUOTE_MOD_NAME) --[[@as QuoteConfigProps]]
    ).bar
    for _, predicate in ipairs {
      extmark_predicates.virt_lines_above,
      extmark_predicates.virt_lines_below,
    } do
      local border = extmark_reader.find(buf, predicate)
      expect.truthy(
        vim.startswith(
          extmark_reader.virt_line_string(border.details.virt_lines[1]),
          bar .. ' '
        ),
        'bar before border'
      )
    end
  end)

  spec.it('cuts every line of a block wider than its box at the box', function()
    local buf = render(SCROLLED_LINES, { max_width = SCROLLED_MAX_WIDTH })
    expect.equal(
      conceal_reader.visible_text(buf, 1),
      SCROLLED_LINES[2]:sub(1, SCROLLED_SHOWN_WIDTH),
      'first line'
    )
    expect.equal(
      conceal_reader.visible_text(buf, 2),
      SCROLLED_LINES[3]:sub(1, SCROLLED_SHOWN_WIDTH),
      'second line'
    )
  end)

  spec.it('moves every line of the block by the same offset', function()
    local buf = render(SCROLLED_LINES, { max_width = SCROLLED_MAX_WIDTH })
    picture_pan.step(buf, 'code_block:1', 1)
    plugin_session.render(buf)
    local offset = picture_pan.STEP_COLUMNS
    for row = 1, 2 do
      expect.equal(
        conceal_reader.visible_text(buf, row),
        SCROLLED_LINES[row + 1]:sub(offset + 1, offset + SCROLLED_SHOWN_WIDTH),
        'row ' .. row
      )
    end
  end)

  spec.it('cuts only the lines near the window', function()
    local lines = { '```' }
    for _ = 1, LONG_BLOCK_LINE_COUNT do
      lines[#lines + 1] = SCROLLED_LINES[2]
    end
    lines[#lines + 1] = '```'
    local buf = render(lines, { max_width = SCROLLED_MAX_WIDTH })
    local shown = SCROLLED_LINES[2]:sub(1, SCROLLED_SHOWN_WIDTH)
    expect.equal(conceal_reader.visible_text(buf, 1), shown, 'first line')
    expect.deep_equal(
      conceal_reader.concealed_texts(buf, LONG_BLOCK_LINE_COUNT),
      {},
      'last line, out of view'
    )
    vim.api.nvim_win_set_cursor(0, { LONG_BLOCK_LINE_COUNT, 0 })
    vim.cmd.redraw()
    plugin_session.render(buf)
    expect.equal(
      conceal_reader.visible_text(buf, LONG_BLOCK_LINE_COUNT),
      shown,
      'last line, in view'
    )
  end)

  spec.it('gives a scrolled block the keys of its language', function()
    local config = {
      max_width = SCROLLED_MAX_WIDTH,
      languages = { lua = { keys = { pan_left = 'H' } } },
    }
    expect.deep_equal(
      pannable_block.find(render(SCROLLED_LINES, config), CONTENT_ROW).keys,
      { pan_left = 'zh', pan_right = 'zl' },
      'default'
    )
    local lua_lines = { '```lua', SCROLLED_LINES[2], '```' }
    expect.deep_equal(
      pannable_block.find(render(lua_lines, config), CONTENT_ROW).keys,
      { pan_left = 'H', pan_right = 'zl' },
      'lua'
    )
  end)

  spec.it('hides nothing in a block that fits its box', function()
    local buf = render(FENCED_LINES)
    expect.deep_equal(
      conceal_reader.concealed_texts(buf, CONTENT_ROW),
      {},
      'concealed'
    )
  end)

  spec.it('renders empty fenced blocks without errors', function()
    local buf = render { '```', '```' }
    expect.truthy(overlay_text_on_row(buf, 0), 'top border')
    expect.truthy(overlay_text_on_row(buf, 1), 'bottom border')
  end)
end)
