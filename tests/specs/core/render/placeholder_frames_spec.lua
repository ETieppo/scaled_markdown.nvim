local buffer_factory = require 'helpers.buffer_factory'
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
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'

local STILL = 'still frame'
local NEXT = 'next frame'

---@param payload string
---@param rows integer[]
---@param image_rows? integer
---@return PositionedImageProps
---@return integer
local function place(payload, rows, image_rows)
  local image_id =
    graphics_image_registry.register_placeholder(payload, 4, image_rows or 2)
  for _, row in ipairs(rows) do
    image_placement_registry.add(
      vim.api.nvim_get_current_buf(),
      { row = row, col = 0, image_id = image_id }
    )
  end
  return assert(graphics_image_registry.positioned(image_id)), image_id
end

---@param text string
---@param sent string[]
---@return integer
local function count(text, sent)
  return select(2, table.concat(sent):gsub(vim.pesc(text), ''))
end

spec.describe('frames of placeholder pictures', function()
  ---@type string[]
  local sent = {}
  ---@type ScreenImagePlacementProps[]
  local reported = {}

  spec.before_each(function()
    plugin_session.start { renderer = 'plain' }
    ---@type string[]
    local lines = {}
    for index = 1, 60 do
      lines[index] = 'line ' .. index
    end
    buffer_factory.from_lines(lines)
    vim.cmd.only()
    vim.wo.number = false
    vim.wo.signcolumn = 'no'
    sent, reported = {}, {}
    stub.replace(
      terminal_capability,
      'protocol',
      function() return 'kitty_placeholder' end
    )
    stub.replace(
      vim.api,
      'nvim_ui_send',
      ---@param output string
      function(output) sent[#sent + 1] = output end
    )
    positioned_image_painter.set_painted_listener(
      function(placements) reported = placements end
    )
  end)

  spec.it('are sent once for every copy of the picture', function()
    local image = place(STILL, { 1, 10 })
    positioned_image_painter.paint()
    expect.equal(count(STILL, sent), 0, 'already on screen')
    expect.equal(#reported, 2, 'both copies reported')
    image.payload = NEXT
    positioned_image_painter.paint()
    expect.equal(count(NEXT, sent), 1, 'sent once')
    positioned_image_painter.request_repaint()
    positioned_image_painter.paint()
    expect.equal(count(NEXT, sent), 1, 'not sent again')
  end)

  spec.it('wait until the picture is on screen', function()
    local image = place(STILL, { 50 })
    image.payload = NEXT
    positioned_image_painter.paint()
    expect.equal(count(NEXT, sent), 0, 'off screen')
    vim.api.nvim_win_set_cursor(0, { 51, 0 })
    vim.cmd.redraw()
    positioned_image_painter.paint()
    expect.equal(count(NEXT, sent), 1, 'on screen')
  end)

  spec.it('play while only a part of the picture is on screen', function()
    local _, image_id = place(STILL, { 2 }, vim.o.lines)
    positioned_image_painter.paint()
    expect.equal(#reported, 1, 'reported')
    expect.equal(reported[1].image_id, image_id, 'picture')
    expect.is_nil(reported[1].strip, 'whole')
  end)

  spec.it('are nothing for a picture that does not move', function()
    place('', { 2 })
    positioned_image_painter.paint()
    expect.equal(#reported, 0, 'nothing to play')
    expect.equal(#sent, 0, 'nothing sent')
  end)
end)
