local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local plugin_session = require 'helpers.plugin_session'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'
local screen_cell_reader =
  require 'scaled_markdown.core.render.screen_cell_reader'
local screen_image_geometry =
  require 'scaled_markdown.core.render.screen_image_geometry'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'

local PAYLOAD = '\27Pq#0~\27\\'
local PLACEHOLDER_PAYLOAD = '\27_Ga=f;AAAA\27\\'
local IMAGE_COLUMNS = 4
local IMAGE_ROWS = 2

---@param line_count integer
---@return string[]
local function build_lines(line_count)
  ---@type string[]
  local lines = {}
  for index = 1, line_count do
    lines[index] = 'line ' .. index
  end
  return lines
end

---@param row integer
---@return integer, integer
local function place_image(row)
  local buf = vim.api.nvim_get_current_buf()
  local image_id = graphics_image_registry.register_positioned(
    PAYLOAD,
    IMAGE_COLUMNS,
    IMAGE_ROWS
  )
  image_placement_registry.add(buf, { row = row, col = 0, image_id = image_id })
  return buf, image_id
end

---@return string[]
local function capture_editor_commands()
  ---@type string[]
  local commands = {}
  local original_cmd = vim.cmd
  stub.replace(
    vim,
    'cmd',
    setmetatable({}, {
      __index = original_cmd,
      ---@param command string
      __call = function(_, command) commands[#commands + 1] = command end,
    })
  )
  return commands
end

---@return string[]
local function capture_terminal_output()
  ---@type string[]
  local sent = {}
  stub.replace(
    vim.api,
    'nvim_ui_send',
    ---@param data string
    function(data)
      if data:find(PAYLOAD, 1, true) then sent[#sent + 1] = data end
    end
  )
  return sent
end

spec.describe('positioned image painter', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain' }
    buffer_factory.from_lines(build_lines(60))
    vim.cmd.only()
    vim.wo.number = false
    vim.wo.signcolumn = 'no'
  end)

  spec.it('sends nothing when there is nothing to draw', function()
    stub.replace(terminal_capability, 'protocol', function() return 'sixel' end)
    positioned_image_painter.reset()
    local sent = stub.spy(vim.api, 'nvim_ui_send')
    positioned_image_painter.request_repaint()
    positioned_image_painter.paint()
    expect.equal(#sent, 0, 'writes to the terminal')
  end)

  spec.it('finds the screen cell of a visible placement', function()
    local _, image_id = place_image(2)
    expect.deep_equal(
      screen_image_geometry.collect(),
      { { screen_row = 3, screen_col = 1, image_id = image_id } },
      'screen position'
    )
  end)

  spec.it('skips placements scrolled out of view', function()
    place_image(50)
    expect.deep_equal(screen_image_geometry.collect(), {}, 'off screen')
  end)

  spec.it('finds a placement above a line that is off screen', function()
    local buf = vim.api.nvim_get_current_buf()
    local height = vim.api.nvim_win_get_height(0)
    ---@type [string, string][][]
    local virt_lines = {}
    for index = 1, height do
      virt_lines[index] = { { '', 'Normal' } }
    end
    local anchor_row = 3
    vim.api.nvim_buf_set_extmark(
      buf,
      vim.api.nvim_create_namespace '',
      anchor_row,
      0,
      { virt_lines = virt_lines, virt_lines_above = true }
    )
    local image_id = graphics_image_registry.register_positioned(
      PAYLOAD,
      IMAGE_COLUMNS,
      IMAGE_ROWS
    )
    image_placement_registry.add(buf, {
      row = anchor_row,
      col = 0,
      col_offset = 2,
      row_offset = 1 - height,
      image_id = image_id,
    })
    vim.cmd.redraw()
    expect.deep_equal(
      screen_image_geometry.collect(),
      { { screen_row = anchor_row + 2, screen_col = 3, image_id = image_id } },
      'second virtual line'
    )
  end)

  spec.it('skips placements inside a closed fold', function()
    place_image(3)
    vim.wo.foldmethod = 'manual'
    vim.cmd '3,6fold'
    expect.deep_equal(screen_image_geometry.collect(), {}, 'folded')
    vim.cmd 'normal! zE'
  end)

  spec.it('skips placements that would reach the last screen rows', function()
    local last_text_row = vim.fn.line 'w$' - 1
    place_image(last_text_row)
    expect.deep_equal(screen_image_geometry.collect(), {}, 'clipped')
  end)

  spec.it('skips placements covered by a floating window', function()
    place_image(2)
    local float_buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_open_win(float_buf, false, {
      relative = 'editor',
      row = 2,
      col = 2,
      width = 10,
      height = 3,
    })
    expect.deep_equal(screen_image_geometry.collect(), {}, 'covered')
  end)

  spec.it('moves a centered placement with horizontal scrolling', function()
    local buf = vim.api.nvim_get_current_buf()
    local image_id = graphics_image_registry.register_positioned(
      PAYLOAD,
      IMAGE_COLUMNS,
      IMAGE_ROWS
    )
    vim.api.nvim_buf_set_lines(
      buf,
      2,
      3,
      false,
      { string.rep(' ', 12) .. string.rep('x', 200) }
    )
    image_placement_registry.add(
      buf,
      { row = 2, col = 12, col_offset = 30, image_id = image_id }
    )
    vim.wo.wrap = false
    vim.fn.winrestview { leftcol = 10 }
    expect.deep_equal(
      screen_image_geometry.collect(),
      { { screen_row = 3, screen_col = 21, image_id = image_id } },
      'scrolled ten columns'
    )
  end)

  spec.it('keeps a placement of the window when scrolled sideways', function()
    local buf = vim.api.nvim_get_current_buf()
    local image_id = graphics_image_registry.register_positioned(
      PAYLOAD,
      IMAGE_COLUMNS,
      IMAGE_ROWS
    )
    vim.api.nvim_buf_set_lines(buf, 2, 3, false, { string.rep('x', 200) })
    image_placement_registry.add(buf, {
      row = 2,
      col = 0,
      col_offset = 30,
      is_window_anchored = true,
      image_id = image_id,
    })
    vim.wo.wrap = false
    vim.fn.winrestview { leftcol = 10 }
    expect.deep_equal(
      screen_image_geometry.collect(),
      { { screen_row = 3, screen_col = 31, image_id = image_id } },
      'where it was'
    )
  end)

  spec.it(
    'moves a placement scrolled off the top with horizontal scrolling',
    function()
      local buf = vim.api.nvim_get_current_buf()
      local image_id = graphics_image_registry.register_positioned(
        PAYLOAD,
        IMAGE_COLUMNS,
        IMAGE_ROWS,
        { 'first', 'second' }
      )
      vim.api.nvim_buf_set_lines(
        buf,
        2,
        3,
        false,
        { string.rep(' ', 20) .. string.rep('x', 200) }
      )
      image_placement_registry.add(
        buf,
        { row = 2, col = 20, image_id = image_id }
      )
      vim.api.nvim_buf_set_extmark(
        buf,
        vim.api.nvim_create_namespace '',
        2,
        0,
        {
          virt_lines = { { { '' } } },
        }
      )
      vim.wo.wrap = false
      vim.fn.winrestview { topline = 4, topfill = 1, leftcol = 10 }
      expect.deep_equal(screen_image_geometry.collect(), {
        { screen_row = 1, screen_col = 11, image_id = image_id, strip = 2 },
      }, 'second strip, scrolled ten columns')
    end
  )

  spec.it('stops an image at the edge when scrolled sideways', function()
    local _, image_id = place_image(2)
    vim.api.nvim_buf_set_lines(0, 4, 5, false, { string.rep('x', 200) })
    vim.wo.wrap = false
    vim.api.nvim_win_set_cursor(0, { 5, 100 })
    vim.fn.winrestview { leftcol = 50 }
    expect.deep_equal(
      screen_image_geometry.collect(),
      { { screen_row = 3, screen_col = 1, image_id = image_id } },
      'left edge'
    )
  end)

  spec.it('draws in a floating window, below the floats over it', function()
    local _, image_id = place_image(2)
    local float = vim.api.nvim_open_win(0, true, {
      relative = 'editor',
      row = 5,
      col = 10,
      width = 30,
      height = 10,
      border = 'single',
      zindex = 50,
    })
    vim.wo[float].signcolumn = 'no'
    expect.deep_equal(
      vim.tbl_filter(
        ---@param placement ScreenImagePlacementProps
        ---@return boolean
        function(placement) return placement.screen_row > 5 end,
        screen_image_geometry.collect()
      ),
      { { screen_row = 9, screen_col = 12, image_id = image_id } },
      'inside its border'
    )
    vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false, {
      relative = 'editor',
      row = 0,
      col = 0,
      width = vim.o.columns,
      height = vim.o.lines,
      zindex = 60,
    })
    expect.deep_equal(screen_image_geometry.collect(), {}, 'covered')
    vim.cmd 'fclose!'
  end)

  spec.it(
    'moves the cursor to each image inside synchronized output',
    function()
      local _, image_id = place_image(2)
      expect.equal(
        positioned_image_painter.build_output {
          { screen_row = 3, screen_col = 5, image_id = image_id },
        },
        '\27[?2026h\0277\27[3;5H' .. PAYLOAD .. '\0278\27[?2026l',
        'output'
      )
    end
  )

  spec.it('draws the cell rows of a clipped image that fit', function()
    local buf = vim.api.nvim_get_current_buf()
    local last_text_row = vim.fn.line 'w$' - 1
    local image_id = graphics_image_registry.register_positioned(
      PAYLOAD,
      IMAGE_COLUMNS,
      IMAGE_ROWS,
      { 'first', 'second' }
    )
    image_placement_registry.add(
      buf,
      { row = last_text_row, col = 0, image_id = image_id }
    )
    expect.deep_equal(screen_image_geometry.collect(), {
      {
        screen_row = last_text_row + 1,
        screen_col = 1,
        image_id = image_id,
        strip = 1,
      },
    }, 'first strip only')
  end)

  spec.it('sends the strip in place of the whole image', function()
    local image_id = graphics_image_registry.register_positioned(
      PAYLOAD,
      IMAGE_COLUMNS,
      IMAGE_ROWS,
      { 'first', 'second' }
    )
    expect.equal(
      positioned_image_painter.build_output {
        { screen_row = 3, screen_col = 5, image_id = image_id, strip = 2 },
      },
      '\27[?2026h\0277\27[3;5Hsecond\0278\27[?2026l',
      'output'
    )
  end)

  spec.it('paints only when sixel is the active protocol', function()
    local sent = capture_terminal_output()
    place_image(2)
    stub.replace(terminal_capability, 'protocol', function() return 'none' end)
    positioned_image_painter.paint()
    expect.equal(#sent, 0, 'nothing painted')
    stub.replace(terminal_capability, 'protocol', function() return 'sixel' end)
    positioned_image_painter.paint()
    expect.equal(#sent, 1, 'painted')
    expect.matches(sent[1], '\27%[3;1H', 'cursor move')
  end)

  spec.it(
    'repaints only when placements change or a repaint is requested',
    function()
      local sent = capture_terminal_output()
      stub.replace(
        terminal_capability,
        'protocol',
        function() return 'sixel' end
      )
      place_image(2)
      positioned_image_painter.paint()
      positioned_image_painter.paint()
      expect.equal(#sent, 1, 'unchanged screen not repainted')
      positioned_image_painter.request_repaint()
      positioned_image_painter.paint()
      expect.equal(#sent, 2, 'requested repaint')
    end
  )

  spec.it('paints added images without clearing the screen', function()
    capture_terminal_output()
    stub.replace(terminal_capability, 'protocol', function() return 'sixel' end)
    place_image(2)
    positioned_image_painter.paint()
    local commands = capture_editor_commands()
    place_image(10)
    positioned_image_painter.paint()
    expect.falsy(vim.tbl_contains(commands, 'mode'), 'no clear')
  end)

  spec.it('clears the screen once when a painted image is dropped', function()
    capture_terminal_output()
    stub.replace(terminal_capability, 'protocol', function() return 'sixel' end)
    local buf = place_image(2)
    place_image(10)
    positioned_image_painter.paint()
    local commands = capture_editor_commands()
    image_placement_registry.clear(buf)
    place_image(10)
    positioned_image_painter.paint()
    local clears = vim.tbl_filter(
      ---@param command string
      function(command) return command == 'mode' end,
      commands
    )
    expect.equal(#clears, 1, 'cleared once')
  end)

  spec.it('places an inline image left of the text it hides', function()
    local buf = vim.api.nvim_get_current_buf()
    vim.api.nvim_buf_set_lines(buf, 0, 1, false, { 'a **b** $x$ c' })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    vim.wo.conceallevel = 2
    local namespace_id = vim.api.nvim_create_namespace 'inline_image'
    for _, start_col in ipairs { 2, 5 } do
      vim.api.nvim_buf_set_extmark(buf, namespace_id, 0, start_col, {
        end_col = start_col + 2,
        conceal = '',
      })
    end
    vim.api.nvim_buf_set_extmark(buf, namespace_id, 0, 8, {
      virt_text = { { '#' } },
      virt_text_pos = 'inline',
    })
    image_placement_registry.add(buf, {
      row = 0,
      col = 8,
      is_inline = true,
      image_id = graphics_image_registry.register_positioned(PAYLOAD, 1, 1),
    })
    local placements = screen_image_geometry.collect()
    expect.equal(#placements, 1, 'placements')
    expect.equal(placements[1].screen_col, 5, 'column')
  end)

  spec.it('places an inline image after other text on its column', function()
    local buf = vim.api.nvim_get_current_buf()
    vim.api.nvim_buf_set_lines(buf, 0, 1, false, { 'ab$x$ c' })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    vim.wo.conceallevel = 2
    vim.treesitter.stop(buf)
    local namespace_id = vim.api.nvim_create_namespace 'inline_image'
    vim.api.nvim_buf_set_extmark(buf, namespace_id, 0, 2, {
      virt_text = { { '###' } },
      virt_text_pos = 'inline',
      priority = 65535,
    })
    vim.api.nvim_buf_set_extmark(buf, namespace_id, 0, 2, {
      virt_text = { { '.....' } },
      virt_text_pos = 'inline',
    })
    vim.api.nvim_buf_set_extmark(buf, namespace_id, 0, 2, {
      end_col = 5,
      conceal = '',
    })
    image_placement_registry.add(buf, {
      row = 0,
      col = 2,
      is_inline = true,
      image_id = graphics_image_registry.register_positioned(PAYLOAD, 3, 1),
    })
    vim.cmd.redraw()
    local placement = screen_image_geometry.collect()[1]
    ---@type string[]
    local cells = {}
    for col = placement.screen_col - 1, placement.screen_col + 3 do
      cells[#cells + 1] = vim.fn.screenstring(placement.screen_row, col)
    end
    expect.equal(table.concat(cells), '.### ', 'cells under the image')
  end)

  spec.it('counts hidden text on the screen row it wraps to', function()
    local buf = vim.api.nvim_get_current_buf()
    local width = vim.api.nvim_win_get_width(0)
    local first_col = width - 3
    local second_col = first_col + #'$x$ and '
    vim.api.nvim_buf_set_lines(buf, 0, 1, false, {
      ('a'):rep(first_col) .. '$x$ and $y$ end',
    })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    vim.wo.wrap = true
    vim.wo.conceallevel = 2
    vim.treesitter.stop(buf)
    local namespace_id = vim.api.nvim_create_namespace 'inline_image'
    for _, col in ipairs { first_col, second_col } do
      vim.api.nvim_buf_set_extmark(buf, namespace_id, 0, col, {
        end_col = col + 3,
        conceal = '',
      })
      vim.api.nvim_buf_set_extmark(buf, namespace_id, 0, col, {
        virt_text = { { '###' } },
        virt_text_pos = 'inline',
      })
    end
    image_placement_registry.add(buf, {
      row = 0,
      col = second_col,
      is_inline = true,
      image_id = graphics_image_registry.register_positioned(PAYLOAD, 3, 1),
    })
    vim.cmd.redraw()
    local placement = screen_image_geometry.collect()[1]
    ---@type string[]
    local cells = {}
    for col = placement.screen_col - 1, placement.screen_col + 3 do
      cells[#cells + 1] = vim.fn.screenstring(placement.screen_row, col)
    end
    expect.equal(table.concat(cells), ' ### ', 'cells under the image')
  end)

  spec.it('sends only the images whose cells were overwritten', function()
    local sent = capture_terminal_output()
    stub.replace(terminal_capability, 'protocol', function() return 'sixel' end)
    place_image(2)
    place_image(10)
    positioned_image_painter.paint()
    positioned_image_painter.request_damage_check()
    positioned_image_painter.paint()
    expect.equal(#sent, 1, 'nothing overwritten')
    vim.api.nvim_buf_set_lines(0, 2, 3, false, { 'other' })
    vim.cmd.redraw()
    positioned_image_painter.request_damage_check()
    positioned_image_painter.paint()
    expect.equal(#sent, 2, 'overwritten image sent')
    expect.matches(sent[2], '\27%[3;1H', 'overwritten image')
    expect.falsy(sent[2]:find '\27%[11;1H', 'other image')
  end)

  spec.it('counts an image as overwritten by a change on both sides', function()
    ---@param left string
    ---@param right string
    ---@return ScreenCellsProps
    local function cells(left, right)
      return { inside = 'image', left = { left }, right = { right } }
    end
    local before = cells('a', 'a')
    expect.falsy(
      screen_cell_reader.is_overwritten(before, cells('b', 'a')),
      'left only'
    )
    expect.falsy(
      screen_cell_reader.is_overwritten(before, cells('a', 'b')),
      'right only'
    )
    expect.truthy(
      screen_cell_reader.is_overwritten(before, cells('b', 'b')),
      'both sides'
    )
  end)

  spec.it('sends an image whose row changed past the cell beside it', function()
    local sent = capture_terminal_output()
    stub.replace(terminal_capability, 'protocol', function() return 'sixel' end)
    local padding_width = IMAGE_COLUMNS + 3
    vim.wo.relativenumber = true
    vim.wo.cursorline = true
    vim.api.nvim_buf_set_extmark(
      0,
      vim.api.nvim_create_namespace 'painter_spec',
      2,
      0,
      {
        virt_text = { { (' '):rep(padding_width), 'Normal' } },
        virt_text_pos = 'overlay',
        hl_mode = 'replace',
      }
    )
    place_image(2)
    vim.cmd.redraw()
    positioned_image_painter.paint()
    expect.equal(#sent, 1, 'first paint')
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    vim.cmd.redraw()
    positioned_image_painter.request_damage_check()
    positioned_image_painter.paint()
    expect.equal(#sent, 2, 'sent when the cursor enters its row')
    vim.api.nvim_win_set_cursor(0, { 4, 0 })
    vim.cmd.redraw()
    positioned_image_painter.request_damage_check()
    positioned_image_painter.paint()
    expect.equal(#sent, 3, 'sent when the cursor leaves its row')
  end)

  spec.it('draws a positioned image beside placeholders', function()
    stub.replace(
      terminal_capability,
      'protocol',
      function() return 'kitty_placeholder' end
    )
    positioned_image_painter.reset()
    ---@type integer[]
    local painted_ids = {}
    positioned_image_painter.set_painted_listener(function(placements)
      painted_ids = vim.tbl_map(
        ---@param placement ScreenImagePlacementProps
        ---@return integer
        function(placement) return placement.image_id end,
        placements
      )
    end)
    local sent = capture_terminal_output()
    local placeholder_id = graphics_image_registry.register_placeholder(
      PLACEHOLDER_PAYLOAD,
      IMAGE_COLUMNS,
      IMAGE_ROWS
    )
    local buf, image_id = place_image(2)
    image_placement_registry.add(
      buf,
      { row = 6, col = 0, image_id = placeholder_id }
    )
    vim.cmd.redraw()
    positioned_image_painter.paint()
    expect.equal(#sent, 1, 'drawn once')
    expect.falsy(
      sent[1]:find(PLACEHOLDER_PAYLOAD, 1, true),
      'no placeholder at a screen position'
    )
    table.sort(painted_ids)
    expect.deep_equal(painted_ids, { placeholder_id, image_id }, 'both play')
    positioned_image_painter.paint()
    expect.equal(#sent, 1, 'not drawn again in the same place')
  end)

  spec.it('clears beside placeholders only for a moved image', function()
    stub.replace(
      terminal_capability,
      'protocol',
      function() return 'kitty_placeholder' end
    )
    positioned_image_painter.reset()
    capture_terminal_output()
    local placeholder_id = graphics_image_registry.register_placeholder(
      PLACEHOLDER_PAYLOAD,
      IMAGE_COLUMNS,
      IMAGE_ROWS
    )
    local buf, image_id = place_image(10)
    image_placement_registry.add(
      buf,
      { row = 2, col = 0, image_id = placeholder_id }
    )
    vim.cmd.redraw()
    positioned_image_painter.paint()
    local commands = capture_editor_commands()
    image_placement_registry.clear(buf)
    image_placement_registry.add(
      buf,
      { row = 10, col = 0, image_id = image_id }
    )
    positioned_image_painter.paint()
    expect.falsy(vim.tbl_contains(commands, 'mode'), 'placeholder left')
    vim.fn.winrestview { topline = 2, lnum = 2 }
    vim.cmd.redraw()
    positioned_image_painter.paint()
    expect.truthy(vim.tbl_contains(commands, 'mode'), 'image moved')
  end)

  spec.it('reports when the last placeholder leaves the screen', function()
    stub.replace(
      terminal_capability,
      'protocol',
      function() return 'kitty_placeholder' end
    )
    positioned_image_painter.reset()
    local painted_count = 0
    positioned_image_painter.set_painted_listener(
      function(placements) painted_count = #placements end
    )
    local placeholder_id = graphics_image_registry.register_placeholder(
      PLACEHOLDER_PAYLOAD,
      IMAGE_COLUMNS,
      IMAGE_ROWS
    )
    image_placement_registry.add(
      vim.api.nvim_get_current_buf(),
      { row = 2, col = 0, image_id = placeholder_id }
    )
    vim.cmd.redraw()
    positioned_image_painter.paint()
    expect.equal(painted_count, 1, 'on screen')
    vim.fn.winrestview { topline = 50, lnum = 50 }
    vim.cmd.redraw()
    positioned_image_painter.paint()
    expect.equal(painted_count, 0, 'gone')
  end)
end)
