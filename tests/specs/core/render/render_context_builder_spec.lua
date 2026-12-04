local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local render_context_builder =
  require 'scaled_markdown.core.render.render_context_builder'
local spec = require 'harness.spec'
local window_geometry = require 'scaled_markdown.core.render.window_geometry'

local NARROW_MAX_WIDTH = 20
local WIDE_MAX_WIDTH = 10000

---@param max_width? integer
---@return RenderContextProps<ModConfigProps>, integer
local function build_context(max_width)
  plugin_session.start {
    renderer = 'plain',
    enabled = false,
    max_width = max_width,
  }
  local buf = buffer_factory.from_lines { 'a' }
  local win = vim.api.nvim_get_current_win()
  local writer = {} --[[@as ExtmarkWriterProps]]
  return render_context_builder.build(buf, win, writer), win
end

spec.describe('render_context_builder', function()
  spec.it('uses the window text area when max_width is unset', function()
    local context, win = build_context()
    expect.equal(
      context.text_area_width,
      window_geometry.text_area_width(win),
      'window width'
    )
  end)

  spec.it('caps the text area at max_width in a wider window', function()
    local context = build_context(NARROW_MAX_WIDTH)
    expect.equal(context.text_area_width, NARROW_MAX_WIDTH, 'capped width')
  end)

  spec.it(
    'keeps the window width when it is narrower than max_width',
    function()
      local context, win = build_context(WIDE_MAX_WIDTH)
      expect.equal(
        context.text_area_width,
        window_geometry.text_area_width(win),
        'window width'
      )
    end
  )
end)
