local expect = require 'harness.assertions'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local tmux_client = require 'scaled_markdown.core.terminal.tmux_client'

local CHUNK_SIZE = 4096

spec.describe('kitty_graphics_protocol with a PNG', function()
  ---@type string
  local sent = ''

  spec.before_each(function()
    sent = ''
    stub.replace(tmux_client, 'is_inside', function() return false end)
    stub.replace(
      vim.api,
      'nvim_ui_send',
      ---@param data string
      function(data) sent = sent .. data end
    )
  end)

  ---@param png string
  local function transmit(png)
    kitty_graphics_protocol.transmit_png {
      image_id = 7,
      png = png,
      columns = 3,
      rows = 2,
    }
  end

  spec.it('sends it for unicode placeholders', function()
    transmit 'png bytes'
    expect.matches(sent, 'a=T,U=1,f=100,t=d,q=2,i=7,c=3,r=2', 'control')
    expect.truthy(sent:find(vim.base64.encode 'png bytes', 1, true), 'data')
  end)

  spec.it('splits a large one into chunks', function()
    transmit(('x'):rep(CHUNK_SIZE))
    local _, count = sent:gsub('\27_G', '')
    expect.equal(count, 2, 'chunks')
  end)
end)
