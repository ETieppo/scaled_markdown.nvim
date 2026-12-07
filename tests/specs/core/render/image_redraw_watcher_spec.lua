local buffer_factory = require 'helpers.buffer_factory'
local buffer_state_store =
  require 'scaled_markdown.core.buffer.buffer_state_store'
local expect = require 'harness.assertions'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local plugin_session = require 'helpers.plugin_session'
local positioned_image_painter =
  require 'scaled_markdown.core.render.positioned_image_painter'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local PAYLOAD = '\27Pq#0~\27\\'
local IMAGE_COLUMNS = 4
local IMAGE_ROWS = 2
local IMAGE_ROW = 2
local LINE_COUNT = 20
local FAR_LINE = 10

---@return string[]
local function build_lines()
  ---@type string[]
  local lines = {}
  for index = 1, LINE_COUNT do
    lines[index] = 'line ' .. index
  end
  return lines
end

---@param is_attached boolean
local function show_buffer_with_image(is_attached)
  local buf = buffer_factory.from_lines(build_lines())
  if is_attached then buffer_state_store.mark_attached(buf) end
  local image_id = graphics_image_registry.register_positioned(
    PAYLOAD,
    IMAGE_COLUMNS,
    IMAGE_ROWS
  )
  image_placement_registry.add(
    buf,
    { row = IMAGE_ROW, col = 0, image_id = image_id }
  )
end

---@param line integer
local function move_cursor_and_redraw(line)
  vim.api.nvim_win_set_cursor(0, { line, 0 })
  vim.cmd.redraw()
end

---@return CallArgumentsProps[]
local function spy_on_repaint_requests()
  move_cursor_and_redraw(FAR_LINE)
  return stub.spy(positioned_image_painter, 'request_damage_check')
end

spec.describe('image redraw watcher', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    vim.cmd.only()
    vim.wo.cursorline = true
  end)

  spec.it(
    'repaints when the cursor line redraws a row with an image',
    function()
      show_buffer_with_image(true)
      local calls = spy_on_repaint_requests()
      move_cursor_and_redraw(IMAGE_ROW + 1)
      expect.at_least(#calls, 1, 'damage check requested')
    end
  )

  spec.it('repaints when the cursor line leaves a row with an image', function()
    show_buffer_with_image(true)
    move_cursor_and_redraw(IMAGE_ROW + 1)
    local calls = stub.spy(positioned_image_painter, 'request_damage_check')
    move_cursor_and_redraw(FAR_LINE)
    expect.at_least(#calls, 1, 'damage check requested')
  end)

  spec.it('repaints when the row after an image redraws', function()
    show_buffer_with_image(true)
    local calls = spy_on_repaint_requests()
    move_cursor_and_redraw(IMAGE_ROW + 2)
    expect.at_least(#calls, 1, 'damage check requested')
  end)

  spec.it(
    'leaves the painter alone when the second row after redraws',
    function()
      show_buffer_with_image(true)
      local calls = spy_on_repaint_requests()
      move_cursor_and_redraw(IMAGE_ROW + 3)
      expect.equal(#calls, 0, 'no repaint')
    end
  )

  spec.it('leaves the painter alone when only other rows redraw', function()
    show_buffer_with_image(true)
    local calls = spy_on_repaint_requests()
    move_cursor_and_redraw(FAR_LINE + 1)
    expect.equal(#calls, 0, 'no repaint')
  end)

  spec.it('repaints when the screen is drawn again unchanged', function()
    show_buffer_with_image(true)
    move_cursor_and_redraw(FAR_LINE)
    local calls = stub.spy(positioned_image_painter, 'request_repaint')
    vim.cmd 'redraw!'
    expect.at_least(#calls, 1, 'repaint requested')
  end)

  spec.it('ignores buffers the plugin is not attached to', function()
    show_buffer_with_image(false)
    local calls = spy_on_repaint_requests()
    move_cursor_and_redraw(IMAGE_ROW + 1)
    expect.equal(#calls, 0, 'no repaint')
  end)
end)
