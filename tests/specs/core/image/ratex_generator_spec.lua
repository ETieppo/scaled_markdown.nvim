local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local fake_ratex = require 'helpers.fake_ratex'
local png_size = require 'scaled_markdown.core.image.png_size'
local ratex_generator = require 'scaled_markdown.core.image.ratex_generator'
local spec = require 'harness.spec'

local COMMAND = 'ratex-render'
local RATEX_VARIABLE = 'SCALED_MARKDOWN_RATEX'
local WAIT_MS = 2000
local COLOR = '#c0caf5'
local OTHER_COLOR = '#ff5555'

---@param texts string[]
---@param options_list? table<string, any>[]
---@return GenerationJobProps[]
local function build_jobs(texts, options_list)
  local folder = vim.fn.tempname()
  vim.fn.mkdir(folder, 'p')
  ---@type GenerationJobProps[]
  local jobs = {}
  for index, text in ipairs(texts) do
    jobs[index] = {
      key = 'key' .. index,
      text = text,
      options = (options_list or {})[index]
        or { font_size = 16, color = COLOR, is_inline = false },
      path = vim.fs.joinpath(folder, ('%04d.png'):format(index)),
    }
  end
  return jobs
end

---@param generator PictureGeneratorProps
---@param jobs GenerationJobProps[]
---@return table<string, string>?
local function run(generator, jobs)
  ---@type table<string, string>?
  local messages = nil
  generator.run(jobs, function(message_by_key) messages = message_by_key end)
  vim.wait(WAIT_MS, function() return messages ~= nil end)
  return messages
end

spec.describe('ratex_generator', function()
  spec.it('runs the command once for formulas that share options', function()
    local calls = fake_ratex.install()
    local jobs = build_jobs { 'x', 'y', 'z' }
    expect.deep_equal(run(ratex_generator.new(COMMAND), jobs), {}, 'messages')
    expect.equal(#calls, 1, 'runs')
    for _, job in ipairs(jobs) do
      expect.truthy(vim.uv.fs_stat(job.path), job.text)
    end
  end)

  spec.it('runs the command once for each set of options', function()
    local calls = fake_ratex.install()
    local jobs = build_jobs({ 'x', 'y', 'z' }, {
      { font_size = 16, color = COLOR, is_inline = false },
      { font_size = 16, color = OTHER_COLOR, is_inline = false },
      { font_size = 16, color = COLOR, is_inline = false },
    })
    run(ratex_generator.new(COMMAND), jobs)
    expect.equal(#calls, 2, 'runs')
    expect.deep_equal(calls[1].lines, { 'x', 'z' }, 'first run')
    expect.deep_equal(calls[2].lines, { 'y' }, 'second run')
  end)

  spec.it('draws the colored formula when the command accepts it', function()
    local calls = fake_ratex.install()
    local jobs = build_jobs({ 'x^2' }, {
      {
        font_size = 16,
        color = COLOR,
        is_inline = false,
        colored_text = [[x^{\textcolor{#ff5555}{2}}]],
      },
    })
    expect.deep_equal(run(ratex_generator.new(COMMAND), jobs), {}, 'messages')
    expect.equal(#calls, 1, 'runs')
    expect.deep_equal(
      calls[1].lines,
      { [[x^{\textcolor{#ff5555}{2}}]] },
      'colored line'
    )
  end)

  spec.it(
    'falls back to the plain formula when the colored one fails',
    function()
      local calls = fake_ratex.install {
        fails = function(line) return line:find('textcolor', 1, true) ~= nil end,
      }
      local jobs = build_jobs({ 'x^2', 'y' }, {
        {
          font_size = 16,
          color = COLOR,
          is_inline = false,
          colored_text = [[x^\textcolor{#ff5555}{2}]],
        },
      })
      expect.deep_equal(run(ratex_generator.new(COMMAND), jobs), {}, 'messages')
      expect.equal(#calls, 2, 'runs')
      expect.deep_equal(calls[2].lines, { 'x^2' }, 'plain retry')
      expect.truthy(vim.uv.fs_stat(jobs[1].path), 'picture')
    end
  )

  spec.it('fails a formula only when its plain form fails', function()
    local calls = fake_ratex.install()
    local jobs = build_jobs({ [[\bad{x}]], [[\bad{y}]] }, {
      {
        font_size = 16,
        color = COLOR,
        is_inline = false,
        colored_text = [[\textcolor{#ff5555}{\bad{x}}]],
      },
    })
    expect.deep_equal(run(ratex_generator.new(COMMAND), jobs), {
      key1 = fake_ratex.FAILURE_MESSAGE,
      key2 = fake_ratex.FAILURE_MESSAGE,
    }, 'messages')
    expect.equal(#calls, 2, 'runs')
  end)

  spec.it('draws the formulas after one that stops the command', function()
    local calls = fake_ratex.install {
      crashes = function(line) return line == 'crash' end,
    }
    local jobs = build_jobs { 'x', 'crash', 'y', 'z' }
    expect.deep_equal(
      run(ratex_generator.new(COMMAND), jobs),
      { key2 = fake_ratex.CRASH_MESSAGE },
      'only the one that stops it fails'
    )
    expect.equal(#calls, 4, 'one run together and three alone')
    expect.truthy(vim.uv.fs_stat(jobs[3].path), 'third drawn')
    expect.truthy(vim.uv.fs_stat(jobs[4].path), 'fourth drawn')
  end)

  spec.it('does not retry when the command cannot start', function()
    local calls = fake_ratex.install { cannot_start = true }
    local jobs = build_jobs({ 'x' }, {
      {
        font_size = 16,
        color = COLOR,
        is_inline = false,
        colored_text = [[\textcolor{#ff5555}{x}]],
      },
    })
    expect.deep_equal(run(ratex_generator.new(COMMAND), jobs), {
      key1 = "'ratex-render' could not be started",
    }, 'messages')
    expect.equal(#calls, 1, 'runs')
  end)

  spec.it('draws formulas with the real command', function()
    local command = vim.env[RATEX_VARIABLE] or ''
    spec.skip_unless(
      command ~= '' and environment.has_executable(command),
      ('needs RaTeX: set %s to its render binary'):format(RATEX_VARIABLE)
    )
    local jobs = build_jobs({
      [[\int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2}]],
      'x^2',
      [[\badcommand{x}]],
    }, {
      { font_size = 20, color = COLOR, is_inline = false },
      {
        font_size = 20,
        color = COLOR,
        is_inline = false,
        colored_text = [[x^\textcolor{#ff5555}{2}]],
      },
      { font_size = 20, color = COLOR, is_inline = false },
    })
    local messages = run(ratex_generator.new(command), jobs) or {}
    expect.matches(
      messages.key3 or '',
      'Undefined control sequence: \\badcommand',
      'message'
    )
    expect.is_nil(messages.key1, 'integral')
    expect.is_nil(messages.key2, 'colored fallback')
    local width, height = png_size.read(jobs[1].path)
    expect.at_least(width or 0, 100, 'integral width')
    expect.equal(height, 48, 'integral height')
    expect.truthy(png_size.read(jobs[2].path), 'fallback picture')
  end)
end)
