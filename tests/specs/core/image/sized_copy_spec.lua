local expect = require 'harness.assertions'
local generated_cache = require 'scaled_markdown.core.image.generated_cache'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local sized_copy = require 'scaled_markdown.core.image.sized_copy'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local WAIT_MS = 2000
local COPY_BYTES = 'png'

---@class FakeCopyRunProps
---@field path string
---@field finish fun(code: integer)

---@type FakeCopyRunProps[]
local runs = {}

---@param command string[]
---@param _ vim.SystemOpts
---@param on_exit fun(result: vim.SystemCompleted)
local function fake_run_async(command, _, on_exit)
  local path = command[#command]
  runs[#runs + 1] = {
    path = path,
    finish = function(code)
      if code == 0 then
        local file = assert(io.open(path, 'wb'))
        file:write(COPY_BYTES)
        file:close()
      end
      on_exit { code = code, signal = 0 }
    end,
  }
end

---@param path string
---@return string[]
local function build_command(path) return { 'magick', path } end

---@param key string
---@return (string|false)[] answers
local function request(key)
  ---@type (string|false)[]
  local answers = {}
  sized_copy.request(
    key,
    build_command,
    function(path) answers[#answers + 1] = path or false end
  )
  return answers
end

---@param answers (string|false)[]
---@return string|false|nil
local function wait_for(answers)
  vim.wait(WAIT_MS, function() return #answers > 0 end)
  return answers[1]
end

---@param key string
---@return string|false|nil
local function make(key)
  local answers = request(key)
  runs[#runs].finish(0)
  return wait_for(answers)
end

spec.describe('sized_copy', function()
  spec.before_each(function()
    stub.replace(process_runner, 'run_async', fake_run_async)
    generated_cache_folder.install()
    runs = {}
  end)

  spec.it('makes a copy once for everyone who asks meanwhile', function()
    local first = request 'whole'
    local second = request 'whole'
    expect.equal(#runs, 1, 'runs')
    expect.equal(#first, 0, 'no answer before it is made')
    runs[1].finish(0)
    local path = wait_for(first)
    expect.truthy(path and vim.uv.fs_stat(path), 'a file')
    expect.equal(wait_for(second), path, 'the same file for both')
  end)

  spec.it('hands out a copy it has without running again', function()
    local path = make 'whole'
    expect.equal(wait_for(request 'whole'), path, 'same file')
    expect.equal(#runs, 1, 'runs')
  end)

  spec.it('makes a copy for each key', function()
    expect.not_equal(make 'whole', make 'band', 'files')
    expect.equal(#runs, 2, 'runs')
  end)

  spec.it(
    'answers with nothing when the copy fails, then tries again',
    function()
      local answers = request 'whole'
      runs[1].finish(1)
      expect.equal(wait_for(answers), false, 'failed')
      expect.truthy(make 'whole', 'made on the second try')
      expect.equal(#runs, 2, 'runs')
    end
  )

  spec.it('makes a copy again when its file is gone', function()
    local path = make 'whole' --[[@as string]]
    vim.fn.delete(path)
    expect.truthy(make 'whole', 'made again')
    expect.equal(#runs, 2, 'runs')
  end)

  spec.it('keeps its copies in the cache folder, within a budget', function()
    local pruned = stub.spy(generated_cache, 'prune')
    local path = make 'whole' --[[@as string]]
    expect.equal(
      vim.fs.dirname(path),
      generated_cache.directory 'sized',
      'folder'
    )
    expect.equal(pruned[1][1], 'sized', 'pruned folder')
    expect.equal(pruned[1][2], 32 * 1024 * 1024, 'budget')
    expect.equal(vim.fn.glob(vim.fs.dirname(path) .. '/work-*'), '', 'no work')
  end)

  spec.it('answers nothing when its folder cannot be written', function()
    stub.replace(
      generated_cache,
      'create_work_folder',
      function() error 'read-only' end
    )
    expect.equal(wait_for(request 'whole'), false, 'no copy')
    expect.equal(#runs, 0, 'runs')
    expect.equal(
      wait_for(request 'whole'),
      false,
      'asked again, still answered'
    )
  end)

  spec.it('says whether a copy is there without making one', function()
    expect.is_nil(sized_copy.find 'whole', 'not made')
    local answers = request 'whole'
    expect.is_nil(sized_copy.find 'whole', 'not while it is being made')
    runs[1].finish(0)
    local path = wait_for(answers)
    expect.equal(sized_copy.find 'whole', path, 'made')
    expect.equal(#runs, 1, 'runs')
  end)

  spec.it('finds a copy made in an earlier session', function()
    local path =
      generated_cache.path('sized', generated_cache.build_key { 'whole' })
    vim.fn.mkdir(vim.fs.dirname(path), 'p')
    local file = assert(io.open(path, 'wb'))
    file:write(COPY_BYTES)
    file:close()
    expect.equal(wait_for(request 'whole'), path, 'found')
    expect.equal(#runs, 0, 'runs')
  end)
end)
