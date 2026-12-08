local expect = require 'harness.assertions'
local playback_icon_overlay =
  require 'scaled_markdown.core.image.playback_icon_overlay'
local playback_icon_shape =
  require 'scaled_markdown.core.image.playback_icon_shape'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

local CELL_WIDTH = 10
local CELL_HEIGHT = 20
local DIAMETER = 40

---@class DecodedOverlayProps
---@field move string
---@field width integer
---@field height integer
---@field alpha_at fun(x: integer, y: integer): integer

---@param opacity number
---@param left integer
---@param top integer
---@return DecodedOverlayProps
local function build(opacity, left, top)
  local output = playback_icon_overlay.build(
    playback_icon_shape.PLAY,
    opacity,
    { left = left, top = top, diameter = DIAMETER }
  )
  ---@type string[]
  local chunks = {}
  for chunk in output:gmatch '\27_G[^;]*;([^\27]*)\27\\' do
    chunks[#chunks + 1] = chunk
  end
  local pixels = vim.base64.decode(table.concat(chunks))
  local width = tonumber(output:match 's=(%d+)') --[[@as integer]]
  local height = tonumber(output:match 'v=(%d+)') --[[@as integer]]
  expect.equal(#pixels, width * height * 4, 'pixels fill the picture')
  return {
    move = output:match '^(.-)\27_G',
    width = width,
    height = height,
    alpha_at = function(x, y) return pixels:byte((y * width + x) * 4 + 4) end,
  }
end

spec.describe('playback_icon_overlay', function()
  spec.before_each(function()
    plugin_session.start { renderer = 'plain' }
    stub.replace(
      terminal_cell_size,
      'resolve',
      function() return { width = CELL_WIDTH, height = CELL_HEIGHT } end
    )
  end)

  spec.it('starts at a cell and pads up to its place', function()
    local overlay = build(1, 33, 47)
    expect.equal(overlay.move, '\27[2B\27[3C', 'cell')
    expect.equal(overlay.width, 3 + DIAMETER, 'width')
    expect.equal(overlay.height, 7 + DIAMETER, 'height')
    expect.equal(overlay.alpha_at(3, 7), 0, 'clear corner')
    expect.equal(overlay.alpha_at(2, 27), 0, 'clear left of the disk')
    expect.equal(overlay.alpha_at(4, 27), 166, 'disk')
    expect.equal(overlay.alpha_at(23, 27), 255, 'glyph')
  end)

  spec.it(
    'does not move within the first cell',
    function() expect.equal(build(1, 9, 19).move, '', 'stays') end
  )

  spec.it('fades out', function()
    local overlay = build(0.5, 0, 0)
    expect.equal(overlay.alpha_at(1, 20), 83, 'disk')
    expect.equal(overlay.alpha_at(20, 20), 128, 'glyph')
  end)
end)
