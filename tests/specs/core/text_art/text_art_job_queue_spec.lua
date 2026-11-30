local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local text_art_factory = require 'helpers.text_art_factory'
local text_art_job_queue =
  require 'scaled_markdown.core.text_art.text_art_job_queue'

local WAIT_MS = 1000
local RENDER_FAILURE = 'render failed'
---@type string[]
local JOB_TEXTS = { 'first', 'second', 'third' }

spec.describe('text_art_job_queue', function()
  spec.it('runs jobs in order and reports their art', function()
    ---@type string[]
    local finished = {}
    for _, text in ipairs(JOB_TEXTS) do
      text_art_job_queue.enqueue(
        function() return text_art_factory.single_line(text) end,
        ---@param art TextArtProps?
        function(art) finished[#finished + 1] = art and art.lines[1] end
      )
    end
    expect.truthy(
      vim.wait(WAIT_MS, function() return #finished == #JOB_TEXTS end),
      'drained'
    )
    expect.deep_equal(finished, JOB_TEXTS, 'order')
  end)

  spec.it('yields to the event loop between jobs', function()
    local is_second_started = false
    ---@type boolean?
    local was_second_started_on_next_tick = nil
    text_art_job_queue.enqueue(
      function() return text_art_factory.single_line 'first' end,
      function()
        vim.schedule(
          function() was_second_started_on_next_tick = is_second_started end
        )
      end
    )
    text_art_job_queue.enqueue(function()
      is_second_started = true
      return text_art_factory.single_line 'second'
    end, function() end)
    expect.falsy(is_second_started, 'nothing runs synchronously')
    expect.truthy(
      vim.wait(WAIT_MS, function() return is_second_started end),
      'second ran'
    )
    expect.equal(was_second_started_on_next_tick, false, 'loop ran in between')
  end)

  spec.it('reports nil for a failing render and keeps draining', function()
    ---@type (TextArtProps|false)[]
    local results = {}
    ---@param art TextArtProps?
    local function collect(art) results[#results + 1] = art or false end
    text_art_job_queue.enqueue(function() error(RENDER_FAILURE) end, collect)
    text_art_job_queue.enqueue(
      function() return text_art_factory.single_line 'after' end,
      collect
    )
    expect.truthy(
      vim.wait(WAIT_MS, function() return #results == 2 end),
      'drained'
    )
    expect.equal(results[1], false, 'failure reported as nil')
    expect.deep_equal(
      results[2],
      text_art_factory.single_line 'after',
      'next job ran'
    )
  end)
end)
