local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local MODULE_NAME = 'scaled_markdown.core.text_art.process_runner'
local LONG_COMMAND = { 'sleep', '60' }
local STUBBORN_COMMAND = { 'sh', '-c', 'trap "" TERM; exec sleep 60' }
local REQUIRED_EXECUTABLES = { 'sh', 'sleep' }
local TRAP_SETTLE_MS = 100
local EXIT_WAIT_MS = 2000
local ALIVE_SIGNAL = 0

---@return process_runner
local function load_runner()
  package.loaded[MODULE_NAME] = nil
  local runner = require(MODULE_NAME)
  package.loaded[MODULE_NAME] = process_runner
  return runner
end

---@param runner process_runner
---@param command string[]
---@param on_exit? fun(result: vim.SystemCompleted)
---@return integer process_id
local function start(runner, command, on_exit)
  local system = vim.system
  local process_id = 0
  stub.replace(vim, 'system', function(...)
    local process = system(...)
    process_id = process.pid
    return process
  end)
  runner.run_async(command, { text = true }, on_exit or function() end)
  stub.restore_all()
  return process_id
end

---@param process_id integer
---@return boolean
local function is_running(process_id)
  return vim.uv.kill(process_id, ALIVE_SIGNAL) == 0
end

spec.describe('process_runner', function()
  spec.before_each(
    function()
      spec.skip_unless(
        environment.has_executables(REQUIRED_EXECUTABLES),
        environment.missing_reason(REQUIRED_EXECUTABLES)
      )
    end
  )

  spec.it('reports the result of a process', function()
    ---@type vim.SystemCompleted?
    local result = nil
    start(
      load_runner(),
      { 'sh', '-c', 'exit 3' },
      function(completed) result = completed end
    )
    vim.wait(EXIT_WAIT_MS, function() return result ~= nil end)
    expect.equal(result and result.code, 3, 'exit code')
  end)

  spec.it('stops every running process', function()
    local runner = load_runner()
    local first, second =
      start(runner, LONG_COMMAND), start(runner, LONG_COMMAND)
    expect.truthy(is_running(first) and is_running(second), 'both started')
    runner.stop_all()
    expect.falsy(is_running(first), 'first process')
    expect.falsy(is_running(second), 'second process')
  end)

  spec.it('stops a process that ignores the request to stop', function()
    local runner = load_runner()
    local process_id = start(runner, STUBBORN_COMMAND)
    vim.wait(TRAP_SETTLE_MS)
    runner.stop_all()
    expect.falsy(is_running(process_id), 'process')
  end)

  spec.it('reports nothing about a process it stopped', function()
    local runner = load_runner()
    local is_reported = false
    start(runner, LONG_COMMAND, function() is_reported = true end)
    runner.stop_all()
    vim.wait(TRAP_SETTLE_MS)
    expect.falsy(is_reported, 'reported')
  end)

  spec.it('starts nothing after it stopped', function()
    local runner = load_runner()
    runner.stop_all()
    expect.equal(start(runner, LONG_COMMAND), 0, 'process id')
  end)

  spec.it('stops its processes when neovim exits', function()
    local calls = stub.spy(process_runner, 'stop_all')
    plugin_session.start()
    vim.api.nvim_exec_autocmds('VimLeavePre', {})
    expect.equal(#calls, 1, 'calls')
  end)
end)
