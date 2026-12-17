local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local synchronized_frame =
  require 'scaled_markdown.core.terminal.synchronized_frame'
local tmux_client = require 'scaled_markdown.core.terminal.tmux_client'

local START = '\27[?2026h'
local END = '\27[?2026l'

---@return string[]
local function capture_events()
  ---@type string[]
  local events = {}
  stub.replace(
    vim.api,
    'nvim_ui_send',
    ---@param data string
    function(data) events[#events + 1] = data end
  )
  return events
end

spec.describe('synchronized_frame', function()
  spec.it('holds the redraw and the output in one frame', function()
    local events = capture_events()
    local is_synchronized = true
    vim.o.termsync = true
    synchronized_frame.draw(function()
      is_synchronized = vim.o.termsync
      events[#events + 1] = 'redraw'
    end, function() return 'output' end)
    expect.deep_equal(events, { START, 'redraw', 'output' .. END }, 'order')
    expect.falsy(is_synchronized, 'neovim ends no frame of its own')
    expect.truthy(vim.o.termsync, 'option restored')
  end)

  spec.it('ends the frame before the output inside tmux', function()
    local events = capture_events()
    stub.replace(tmux_client, 'is_inside', function() return true end)
    synchronized_frame.draw(
      function() events[#events + 1] = 'redraw' end,
      function() return 'output' end
    )
    expect.deep_equal(events, { START, 'redraw', END .. 'output' }, 'order')
  end)

  spec.it('leaves the option off when it was off', function()
    capture_events()
    vim.o.termsync = false
    synchronized_frame.draw(function() end, function() return '' end)
    expect.falsy(vim.o.termsync, 'option unchanged')
    vim.o.termsync = true
  end)

  spec.it('sends the end of the frame before it returns', function()
    local events = capture_events()
    stub.replace(
      vim.api,
      'nvim__redraw',
      function() events[#events + 1] = 'flush' end
    )
    synchronized_frame.draw(function() end, function() return 'output' end)
    expect.deep_equal(events, { START, 'output' .. END, 'flush' }, 'order')
  end)

  spec.it('starts no frame while neovim exits', function()
    local events = capture_events()
    stub.replace(vim, 'v', { exiting = 0 })
    synchronized_frame.draw(function() end, function() return 'output' end)
    expect.deep_equal(events, {}, 'nothing sent')
  end)

  spec.it('waits on exit until the terminal has shown the frame', function()
    local has_answered = false
    stub.replace(
      vim.api,
      'nvim_ui_send',
      ---@param data string
      function(data)
        if data ~= '\27[c' then return end
        vim.defer_fn(function()
          has_answered = true
          vim.api.nvim_exec_autocmds(
            'TermResponse',
            { data = { sequence = '\27[?65;4c' } }
          )
        end, 20)
      end
    )
    synchronized_frame.draw(function() end, function() return 'output' end)
    synchronized_frame.wait_until_shown()
    expect.truthy(has_answered, 'answer awaited')
  end)

  spec.it('asks the terminal nothing on exit when it drew nothing', function()
    capture_events()
    synchronized_frame.draw(function() end, function() return '' end)
    stub.replace(vim, 'wait', function() return true end)
    synchronized_frame.wait_until_shown()
    local events = capture_events()
    synchronized_frame.wait_until_shown()
    expect.deep_equal(events, {}, 'nothing sent')
  end)

  spec.it('ends the frame when the redraw fails', function()
    local events = capture_events()
    local is_drawn = pcall(
      synchronized_frame.draw,
      function() error 'failed' end,
      function() return 'output' end
    )
    expect.falsy(is_drawn, 'error kept')
    expect.deep_equal(events, { START, END }, 'frame ended')
    expect.truthy(vim.o.termsync, 'option restored')
  end)
end)
