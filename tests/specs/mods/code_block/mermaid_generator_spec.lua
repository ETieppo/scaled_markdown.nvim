local expect = require 'harness.assertions'
local file_reader = require 'scaled_markdown.core.file.file_reader'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local mermaid_generator =
  require 'scaled_markdown.mods.code_block.mermaid_generator'
local png_size = require 'scaled_markdown.core.image.png_size'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local puppeteer_config =
  require 'scaled_markdown.mods.code_block.puppeteer_config'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local BROKEN_MARKER = 'broken'
local PARSE_ERROR_STDERR = table.concat({
  'Error: Parse error on line 2:',
  '...lowchart LR  A --> --> ((( broken',
  '----------------------^',
  "Expecting 'AMP', 'COLON', ..., got 'LINK'",
  'Parser.parseError (https://mermaid-cli-intercept.invalid/mermaid.js:1:2)',
}, '\n')
local PARSE_ERROR_MESSAGE = table.concat({
  'Error: Parse error on line 2:',
  '...lowchart LR  A --> --> ((( broken',
  '----------------------^',
  "Expecting 'AMP', 'COLON', ..., got 'LINK'",
}, '\n')
local MERMAID_CONFIG = '{"theme":"base","themeVariables":{"darkMode":true}}'
local OTHER_MERMAID_CONFIG = '{"theme":"base","themeVariables":{}}'
local WAIT_MS = 2000

---@class FakeRunProps
---@field command string[]
---@field options vim.SystemOpts

---@param command string[]
---@param flag string
---@return string?
local function argument(command, flag)
  for index, value in ipairs(command) do
    if value == flag then return command[index + 1] end
  end
  return nil
end

---@param path string
---@return integer
local function count_fences(path)
  local _, count = (file_reader.read(path) or ''):gsub('```mermaid', '')
  return count
end

---@param command string[]
---@return vim.SystemCompleted
local function fake_mmdc(command)
  local input = argument(command, '-i') --[[@as string]]
  local output = argument(command, '-o') --[[@as string]]
  local content = file_reader.read(input) or ''
  if content:find(BROKEN_MARKER, 1, true) then
    return { code = 1, signal = 0, stdout = '', stderr = PARSE_ERROR_STDERR }
  end
  if vim.endswith(input, '.md') then
    for index = 1, count_fences(input) do
      generated_cache_folder.write_png(
        (output:gsub('%.md$', ('-%d.png'):format(index))),
        100 * index,
        50
      )
    end
  else
    generated_cache_folder.write_png(output, 784, 178)
  end
  return { code = 0, signal = 0, stdout = '', stderr = '' }
end

---@return FakeRunProps[]
local function install_fake_mmdc()
  ---@type FakeRunProps[]
  local runs = {}
  stub.replace(
    process_runner,
    'run_async',
    ---@param command string[]
    ---@param options vim.SystemOpts
    ---@param on_exit fun(result: vim.SystemCompleted)
    function(command, options, on_exit)
      runs[#runs + 1] = { command = command, options = options }
      on_exit(fake_mmdc(command))
    end
  )
  return runs
end

---@param folder string
---@param key string
---@param text string
---@param mermaid_config? string
---@return GenerationJobProps
local function job(folder, key, text, mermaid_config)
  ---@type MermaidOptionsProps
  local options = {
    command = 'mmdc',
    mermaid_config = mermaid_config or MERMAID_CONFIG,
    scale = 2,
  }
  return {
    key = key,
    text = text,
    options = options,
    path = vim.fs.joinpath(folder, key .. '.png'),
  }
end

---@param jobs GenerationJobProps[]
---@return table<string, string>
local function run(jobs)
  ---@type table<string, string>?
  local messages = nil
  mermaid_generator.GENERATOR.run(
    jobs,
    function(message_by_key) messages = message_by_key end
  )
  vim.wait(WAIT_MS, function() return messages ~= nil end)
  expect.truthy(messages, 'finished')
  return messages --[[@as table<string, string>]]
end

---@return string
local function new_folder()
  local folder = vim.fn.tempname()
  vim.fn.mkdir(folder, 'p')
  return folder
end

spec.describe('mermaid_generator', function()
  spec.it('settles edits made in quick succession into one run', function()
    expect.equal(mermaid_generator.GENERATOR.name, 'mermaid', 'name')
    expect.at_least(mermaid_generator.GENERATOR.settle_ms, 300, 'settle')
  end)

  spec.it('draws several diagrams in one run', function()
    local runs = install_fake_mmdc()
    local folder = new_folder()
    local jobs = {
      job(folder, 'a', 'flowchart LR\n  A --> B'),
      job(folder, 'b', 'flowchart LR\n  C --> D'),
    }
    expect.deep_equal(run(jobs), {}, 'messages')
    expect.equal(#runs, 1, 'runs')
    local command = runs[1].command
    expect.deep_equal(command, {
      'mmdc',
      '-p',
      vim.fs.joinpath(folder, 'puppeteer-1.json'),
      '-c',
      vim.fs.joinpath(folder, 'mermaid-1.json'),
      '-i',
      vim.fs.joinpath(folder, 'batch-1.md'),
      '-o',
      vim.fs.joinpath(folder, 'batch-1', 'diagrams.md'),
      '-b',
      'transparent',
      '-s',
      '2',
      '-q',
      '-e',
      'png',
    }, 'command')
    expect.equal(runs[1].options.timeout, 60000, 'timeout')
    expect.equal(
      file_reader.read(argument(command, '-c') --[[@as string]]),
      MERMAID_CONFIG,
      'mermaid config'
    )
    expect.deep_equal(
      vim.json.decode(
        file_reader.read(argument(command, '-p') --[[@as string]]) or ''
      ),
      { args = { puppeteer_config.NETWORK_BLOCK_ARGUMENT } },
      'puppeteer config'
    )
    expect.equal(
      (png_size.read(jobs[2].path)),
      200,
      'second picture where the second job wants it'
    )
    expect.truthy(vim.uv.fs_stat(jobs[1].path), 'first picture')
  end)

  spec.it('runs each diagram alone when the run fails', function()
    local runs = install_fake_mmdc()
    local folder = new_folder()
    local jobs = {
      job(folder, 'good', 'flowchart LR\n  A --> B'),
      job(folder, 'bad', 'flowchart LR\n  A --> --> ((( broken'),
      job(folder, 'fine', 'pie\n  "x" : 1'),
    }
    expect.deep_equal(
      run(jobs),
      { bad = PARSE_ERROR_MESSAGE },
      'only the broken one fails'
    )
    expect.equal(#runs, 4, 'one run together and three alone')
    local single = runs[2].command
    expect.equal(
      argument(single, '-i'),
      vim.fs.joinpath(folder, 'good.mmd'),
      'input'
    )
    expect.equal(argument(single, '-o'), jobs[1].path, 'output')
    expect.falsy(vim.tbl_contains(single, '-e'), 'format from the name')
    expect.truthy(vim.uv.fs_stat(jobs[1].path), 'good drawn')
    expect.falsy(vim.uv.fs_stat(jobs[2].path), 'bad not drawn')
    expect.truthy(vim.uv.fs_stat(jobs[3].path), 'fine drawn')
  end)

  spec.it('runs three diagrams at a time when the run fails', function()
    ---@type fun()[]
    local waiting = {}
    local started_count = 0
    stub.replace(
      process_runner,
      'run_async',
      ---@param command string[]
      ---@param _ vim.SystemOpts
      ---@param on_exit fun(result: vim.SystemCompleted)
      function(command, _, on_exit)
        started_count = started_count + 1
        local result = fake_mmdc(command)
        if started_count == 1 then
          on_exit(result)
          return
        end
        waiting[#waiting + 1] = function() on_exit(result) end
      end
    )
    local folder = new_folder()
    ---@type GenerationJobProps[]
    local jobs = { job(folder, 'bad', 'flowchart LR\n  A --> --> ((( broken') }
    for index = 1, 4 do
      jobs[#jobs + 1] = job(folder, 'good' .. index, 'flowchart LR\n  A --> B')
    end
    local is_done = false
    mermaid_generator.GENERATOR.run(jobs, function() is_done = true end)
    vim.wait(WAIT_MS, function() return #waiting == 3 end)
    expect.equal(started_count, 4, 'one run together, then three at once')
    table.remove(waiting, 1)()
    vim.wait(WAIT_MS, function() return #waiting == 3 end)
    expect.equal(started_count, 5, 'the next starts when one ends')
    expect.falsy(is_done, 'not done while some run')
    for _ = 1, #jobs do
      local finish = table.remove(waiting, 1)
      if finish then finish() end
      vim.wait(WAIT_MS, function() return #waiting > 0 or is_done end)
    end
    expect.truthy(is_done, 'done')
    expect.equal(started_count, 6, 'one run together and five alone')
  end)

  spec.it('runs a lone diagram without a batch', function()
    local runs = install_fake_mmdc()
    local folder = new_folder()
    local jobs = { job(folder, 'only', 'flowchart LR\n  A --> B') }
    expect.deep_equal(run(jobs), {}, 'messages')
    expect.equal(#runs, 1, 'runs')
    expect.equal(argument(runs[1].command, '-o'), jobs[1].path, 'output')
  end)

  spec.it('runs diagrams in different colors apart', function()
    local runs = install_fake_mmdc()
    local folder = new_folder()
    run {
      job(folder, 'dark', 'graph TD\n  A'),
      job(folder, 'light', 'graph TD\n  A', OTHER_MERMAID_CONFIG),
    }
    expect.equal(#runs, 2, 'runs')
    expect.equal(
      file_reader.read(argument(runs[2].command, '-c') --[[@as string]]),
      OTHER_MERMAID_CONFIG,
      'second config'
    )
  end)

  spec.it('reports a puppeteer config it cannot read on every job', function()
    local runs = install_fake_mmdc()
    local folder = new_folder()
    local broken = job(folder, 'a', 'graph TD\n  A')
    broken.options.puppeteer_config = vim.fs.joinpath(folder, 'missing.json')
    local messages = run { broken }
    expect.matches(messages.a, 'cannot read puppeteer_config', 'message')
    expect.equal(#runs, 0, 'runs')
  end)

  spec.it('runs mermaid-cli in its work folder, not where neovim is', function()
    local runs = install_fake_mmdc()
    local folder = new_folder()
    run {
      job(folder, 'a', 'flowchart LR\n  A --> B'),
      job(folder, 'b', 'flowchart LR\n  A --> --> ((( broken'),
    }
    expect.equal(#runs, 3, 'one run together and two alone')
    for _, started in ipairs(runs) do
      expect.equal(started.options.cwd, folder, 'working directory')
    end
  end)

  spec.it('draws every diagram alone when a run wrote too many', function()
    local folder = new_folder()
    ---@type string[][]
    local commands = {}
    stub.replace(
      process_runner,
      'run_async',
      ---@param command string[]
      ---@param on_exit fun(result: vim.SystemCompleted)
      function(command, _, on_exit)
        commands[#commands + 1] = command
        local output = argument(command, '-o') --[[@as string]]
        if vim.endswith(output, '.md') then
          for index = 1, 3 do
            generated_cache_folder.write_png(
              (output:gsub('%.md$', ('-%d.png'):format(index))),
              100 * index,
              50
            )
          end
        else
          generated_cache_folder.write_png(output, 784, 178)
        end
        on_exit { code = 0, signal = 0, stdout = '', stderr = '' }
      end
    )
    local jobs = {
      job(folder, 'a', 'flowchart LR\n  A --> B'),
      job(folder, 'b', 'pie\n  "x" : 1'),
    }
    expect.deep_equal(run(jobs), {}, 'messages')
    expect.equal(#commands, 3, 'one run together and two alone')
    expect.equal((png_size.read(jobs[1].path)), 784, 'first drawn alone')
    expect.equal((png_size.read(jobs[2].path)), 784, 'second drawn alone')
  end)
end)
