local expect = require 'harness.assertions'
local frame_pacer = require 'scaled_markdown.core.terminal.frame_pacer'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local synchronized_frame =
  require 'scaled_markdown.core.terminal.synchronized_frame'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'

local QUERY = '\27[c'
local ANSWER = '\27[?65;4c'
local OTHER_ANSWER = '\27]11;rgb:0000/0000/0000'
local ANSWER_TIMEOUT_MS = 5000
local ANSWER_DELAY_MS = 20

---@type string[]
local sent = {}

---@param sequence string
local function answer(sequence)
  vim.api.nvim_exec_autocmds('TermResponse', { data = { sequence = sequence } })
end

spec.describe('frame_pacer', function()
  spec.before_each(function()
    sent = {}
    stub.replace(
      vim.api,
      'nvim_ui_send',
      ---@param output string
      function(output) sent[#sent + 1] = output end
    )
    terminal_query.handle_response(ANSWER)
    frame_pacer.start()
  end)
  spec.after_each(function()
    terminal_query.reset()
    frame_pacer.start()
  end)

  spec.it('waits until the terminal has read a frame', function()
    expect.falsy(frame_pacer.is_waiting(), 'nothing sent')
    frame_pacer.send 'frame'
    expect.deep_equal(sent, { 'frame' .. QUERY }, 'frame and question')
    expect.truthy(frame_pacer.is_waiting(), 'sent')
    answer(OTHER_ANSWER)
    expect.truthy(frame_pacer.is_waiting(), 'answer to something else')
    answer(ANSWER)
    expect.falsy(frame_pacer.is_waiting(), 'answered')
  end)

  spec.it('asks nothing of a terminal that has never answered', function()
    terminal_query.reset()
    frame_pacer.send 'frame'
    expect.deep_equal(sent, { 'frame' }, 'only the frame')
    expect.falsy(frame_pacer.is_waiting(), 'not waiting')
  end)

  spec.it('goes on when an answer is lost', function()
    local now = 0
    stub.replace(vim.uv, 'now', function() return now end)
    frame_pacer.send 'frame'
    now = ANSWER_TIMEOUT_MS - 1
    expect.truthy(frame_pacer.is_waiting(), 'waiting')
    now = ANSWER_TIMEOUT_MS
    expect.falsy(frame_pacer.is_waiting(), 'given up')
  end)

  spec.it('sends nothing while neovim exits', function()
    stub.replace(vim, 'v', { exiting = 0 })
    expect.truthy(frame_pacer.is_waiting(), 'waiting')
  end)

  spec.it('takes the last answer before neovim is suspended', function()
    local is_held = false
    frame_pacer.send 'frame'
    vim.defer_fn(function()
      answer(ANSWER)
      is_held = frame_pacer.is_waiting()
    end, ANSWER_DELAY_MS)
    vim.api.nvim_exec_autocmds('VimSuspend', {})
    expect.truthy(is_held, 'no other frame meanwhile')
    expect.falsy(frame_pacer.is_waiting(), 'answered')
  end)

  spec.it('takes the last answer before neovim exits', function()
    synchronized_frame.draw(function() end, function() return '' end)
    frame_pacer.send 'frame'
    sent = {}
    local sent_before_answer = -1
    vim.defer_fn(function()
      sent_before_answer = #sent
      answer(ANSWER)
      vim.defer_fn(function() answer(ANSWER) end, ANSWER_DELAY_MS)
    end, ANSWER_DELAY_MS)
    synchronized_frame.wait_until_shown()
    expect.equal(sent_before_answer, 0, 'asks nothing until then')
    expect.deep_equal(sent, { QUERY }, 'asks once more')
  end)
end)
