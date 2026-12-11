local expect = require 'harness.assertions'
local fake_ratex = require 'helpers.fake_ratex'
local ratex_run = require 'scaled_markdown.core.image.ratex_run'
local spec = require 'harness.spec'

local COMMAND = 'ratex-render'
local WAIT_MS = 200
---@type RatexJobOptionsProps
local OPTIONS = { font_size = 16, color = '#c0caf5', is_inline = false }

---@param attempts RatexAttemptProps[]
---@param options? RatexJobOptionsProps
---@return table<integer, RatexFailureProps>?
local function run(attempts, options)
  ---@type table<integer, RatexFailureProps>?
  local failures = nil
  ratex_run.run(
    COMMAND,
    options or OPTIONS,
    attempts,
    vim.fn.tempname(),
    function(failure_by_index) failures = failure_by_index end
  )
  vim.wait(WAIT_MS, function() return failures ~= nil end)
  return failures
end

---@return string
local function new_path() return vim.fn.tempname() .. '.png' end

spec.describe('ratex_run', function()
  spec.it('moves each picture to the path of its formula', function()
    local calls = fake_ratex.install()
    local first_path, second_path = new_path(), new_path()
    local failures = run {
      { text = 'x^2', path = first_path },
      { text = [[\frac{1}{2}]], path = second_path },
    }
    expect.deep_equal(failures, {}, 'failures')
    expect.truthy(vim.uv.fs_stat(first_path), 'first picture')
    expect.truthy(vim.uv.fs_stat(second_path), 'second picture')
    expect.deep_equal(calls[1].lines, { 'x^2', [[\frac{1}{2}]] }, 'lines')
  end)

  spec.it('passes size, color and style to the command', function()
    local calls = fake_ratex.install()
    run({ { text = 'x', path = new_path() } }, {
      font_size = 21,
      color = '#ffffff',
      is_inline = true,
    })
    local command = calls[1].command
    expect.equal(command[1], COMMAND, 'command')
    expect.equal(fake_ratex.argument(command, '--font-size'), '21', 'size')
    expect.equal(fake_ratex.argument(command, '--color'), '#ffffff', 'color')
    expect.equal(
      fake_ratex.argument(command, '--background-color'),
      'transparent',
      'background'
    )
    expect.equal(fake_ratex.argument(command, '--padding'), '0', 'padding')
    expect.contains(command, '--inline', 'inline style')
  end)

  spec.it('reports the message of a formula that failed', function()
    fake_ratex.install()
    local good_path = new_path()
    local failures = run {
      { text = [[\bad{x}]], path = new_path() },
      { text = 'y', path = good_path },
    }
    expect.deep_equal(failures, {
      [1] = { message = fake_ratex.FAILURE_MESSAGE, is_formula_error = true },
    }, 'failures')
    expect.truthy(vim.uv.fs_stat(good_path), 'later picture keeps its place')
  end)

  spec.it('fails every formula when the command cannot start', function()
    fake_ratex.install { cannot_start = true }
    local failures = run {
      { text = 'x', path = new_path() },
      { text = 'y', path = new_path() },
    }
    ---@type RatexFailureProps
    local failure = {
      message = "'ratex-render' could not be started",
      is_formula_error = false,
    }
    expect.deep_equal(failures, { failure, failure }, 'failures')
  end)

  spec.it('keeps every formula on one line that the command reads', function()
    expect.equal(ratex_run.to_line '  a +\n  b  ', 'a + b', 'joined')
    expect.equal(ratex_run.to_line '', '{}', 'empty')
    expect.equal(ratex_run.to_line '#x', '{}#x', 'comment marker')
    expect.equal(ratex_run.to_line '%x', '{}%x', 'percent marker')
  end)

  spec.it(
    'keeps a line the command would skip for its unicode space',
    function()
      ---@type table<string, string>
      local line_by_case = {
        ['no-break space'] = '\194\160',
        ['wide space'] = '\227\128\128',
        ['line separator'] = '\226\128\168',
        ['narrow space, then a comment marker'] = '\226\128\175 #x',
        ['no-break space, then a percent'] = '\194\160%x',
      }
      for case, line in pairs(line_by_case) do
        expect.equal(ratex_run.to_line(line), '{}' .. line, case)
      end
      expect.equal(
        ratex_run.to_line '\194\160x',
        '\194\160x',
        'a formula after a space is left alone'
      )
    end
  )

  spec.it('marks a formula the command never reported', function()
    fake_ratex.install {
      crashes = function(line) return line == 'crash' end,
    }
    local failures = run {
      { text = 'x', path = new_path() },
      { text = 'crash', path = new_path() },
      { text = 'y', path = new_path() },
    } or {}
    expect.is_nil(failures[1], 'reported before the crash')
    for index = 2, 3 do
      expect.equal(failures[index].message, fake_ratex.CRASH_MESSAGE, 'message')
      expect.falsy(failures[index].is_formula_error, 'not the formula')
      expect.truthy(failures[index].is_unreported, 'not reported')
    end
  end)
end)
