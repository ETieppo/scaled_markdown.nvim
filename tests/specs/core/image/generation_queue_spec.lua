local expect = require 'harness.assertions'
local generated_cache = require 'scaled_markdown.core.image.generated_cache'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local generation_queue = require 'scaled_markdown.core.image.generation_queue'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local SETTLE_MS = 10
local WAIT_MS = 80

---@class QueueRunProps
---@field jobs GenerationJobProps[]
---@field finish fun(message_by_key: table<string, string>)

---@param name string
---@return PictureGeneratorProps generator
---@return QueueRunProps[] runs
local function new_generator(name)
  ---@type QueueRunProps[]
  local runs = {}
  ---@type PictureGeneratorProps
  local generator = {
    name = name,
    version = '1',
    settle_ms = SETTLE_MS,
    run = function(jobs, on_done)
      runs[#runs + 1] = { jobs = jobs, finish = on_done }
    end,
  }
  return generator, runs
end

---@param generator PictureGeneratorProps
---@param key string
---@param outcomes table<string, string|boolean>
---@param is_wanted? boolean
local function add(generator, key, outcomes, is_wanted)
  generation_queue.add(generator, {
    key = key,
    text = 'text of ' .. key,
    options = {},
    is_wanted = function() return is_wanted ~= false end,
    on_done = function(message) outcomes[key] = message or true end,
  })
end

---@param run QueueRunProps
local function write_all(run)
  for _, job in ipairs(run.jobs) do
    generated_cache_folder.write_png(job.path, 10, 10)
  end
end

spec.describe('generation_queue', function()
  spec.before_each(function() generated_cache_folder.install() end)

  spec.it('hands requests that arrive together to one run', function()
    local generator, runs = new_generator 'together'
    ---@type table<string, string|boolean>
    local outcomes = {}
    add(generator, 'a', outcomes)
    add(generator, 'b', outcomes)
    vim.wait(WAIT_MS)
    expect.equal(#runs, 1, 'runs')
    expect.equal(#runs[1].jobs, 2, 'jobs')
    expect.equal(runs[1].jobs[2].text, 'text of b', 'text')
    write_all(runs[1])
    runs[1].finish {}
    vim.wait(WAIT_MS)
    expect.deep_equal(outcomes, { a = true, b = true }, 'outcomes')
    expect.truthy(
      vim.uv.fs_stat(generated_cache.path('together', 'a')),
      'stored'
    )
  end)

  spec.it('reports the message of a picture that failed', function()
    local generator, runs = new_generator 'failing'
    ---@type table<string, string|boolean>
    local outcomes = {}
    add(generator, 'good', outcomes)
    add(generator, 'bad', outcomes)
    add(generator, 'silent', outcomes)
    vim.wait(WAIT_MS)
    generated_cache_folder.write_png(runs[1].jobs[1].path, 10, 10)
    runs[1].finish { bad = 'Undefined control sequence' }
    vim.wait(WAIT_MS)
    expect.deep_equal(outcomes, {
      good = true,
      bad = 'Undefined control sequence',
      silent = 'no picture was written',
    }, 'outcomes')
  end)

  spec.it('drops a request nothing wants anymore', function()
    local generator, runs = new_generator 'dropping'
    ---@type table<string, string|boolean>
    local outcomes = {}
    add(generator, 'gone', outcomes, false)
    vim.wait(WAIT_MS)
    expect.equal(#runs, 0, 'runs')
    expect.deep_equal(outcomes, { gone = true }, 'released')
  end)

  spec.it('runs one batch at a time', function()
    local generator, runs = new_generator 'serial'
    ---@type table<string, string|boolean>
    local outcomes = {}
    add(generator, 'first', outcomes)
    vim.wait(WAIT_MS)
    add(generator, 'second', outcomes)
    vim.wait(WAIT_MS)
    expect.equal(#runs, 1, 'while the first runs')
    write_all(runs[1])
    runs[1].finish {}
    vim.wait(WAIT_MS)
    expect.equal(#runs, 2, 'after the first')
    expect.equal(runs[2].jobs[1].key, 'second', 'second batch')
  end)

  spec.it('goes on after a run that could not start', function()
    local generator, runs = new_generator 'restarting'
    ---@type table<string, string|boolean>
    local outcomes = {}
    local create_work_folder = generated_cache.create_work_folder
    stub.replace(
      generated_cache,
      'create_work_folder',
      function() error 'E739: Cannot create directory' end
    )
    add(generator, 'unlucky', outcomes)
    vim.wait(WAIT_MS)
    expect.equal(#runs, 0, 'runs')
    expect.truthy(
      tostring(outcomes.unlucky):find('E739', 1, true),
      'the reason reaches the request'
    )
    stub.replace(generated_cache, 'create_work_folder', create_work_folder)
    add(generator, 'next', outcomes)
    vim.wait(WAIT_MS)
    expect.equal(#runs, 1, 'the next run starts')
    write_all(runs[1])
    runs[1].finish {}
    vim.wait(WAIT_MS)
    expect.equal(outcomes.next, true, 'and is kept')
  end)

  spec.it('fails the requests of a generator that raises an error', function()
    ---@type table<string, string|boolean>
    local outcomes = {}
    ---@type PictureGeneratorProps
    local generator = {
      name = 'raising',
      version = '1',
      settle_ms = SETTLE_MS,
      run = function() error 'broken generator' end,
    }
    add(generator, 'a', outcomes)
    vim.wait(WAIT_MS)
    expect.truthy(
      tostring(outcomes.a):find('broken generator', 1, true),
      'message'
    )
    expect.is_nil(
      vim.uv.fs_stat(
        vim.fs.joinpath(generated_cache.directory 'raising', 'work-1-1')
      ),
      'no work folder is left'
    )
  end)
end)
