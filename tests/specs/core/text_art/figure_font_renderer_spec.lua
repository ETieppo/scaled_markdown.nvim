local expect = require 'harness.assertions'
local figlet_renderer = require 'scaled_markdown.core.text_art.figlet_renderer'
local figure_font_renderer =
  require 'scaled_markdown.core.text_art.figure_font_renderer'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local toilet_renderer = require 'scaled_markdown.core.text_art.toilet_renderer'

local TEXT = 'Hi there'
local FONT = 'future'
local WIDTH = 42
local MISSING_EXECUTABLE = 'scaled_markdown_missing_executable'
local EXISTING_EXECUTABLE = 'sh'

---@param result vim.SystemCompleted
---@return string[][]
local function stub_process(result)
  ---@type string[][]
  local commands = {}
  stub.replace(
    process_runner,
    'run_async',
    ---@param command string[]
    ---@param _ vim.SystemOpts
    ---@param on_exit fun(result: vim.SystemCompleted)
    function(command, _, on_exit)
      commands[#commands + 1] = command
      on_exit(result)
    end
  )
  return commands
end

---@param renderer TextArtRendererProps
---@return TextArtProps|false
local function render(renderer)
  ---@type TextArtProps|false
  local art = false
  renderer.render_async(
    TEXT,
    { font = FONT },
    WIDTH,
    ---@param result TextArtProps?
    function(result) art = result or false end
  )
  return art
end

spec.describe('figure_font_renderer', function()
  spec.it('builds the toilet and figlet command lines', function()
    local commands = stub_process { code = 0, signal = 0, stdout = 'x' }
    render(toilet_renderer)
    render(figlet_renderer)
    expect.deep_equal(commands, {
      { 'toilet', '--font', FONT, '--width', tostring(WIDTH), '--', TEXT },
      { 'figlet', '-f', FONT, '-w', tostring(WIDTH), '--', TEXT },
    }, 'commands')
  end)

  spec.it('trims blank edge lines of the output', function()
    stub_process { code = 0, signal = 0, stdout = '\n  \nart\nline\n\n' }
    expect.deep_equal(render(toilet_renderer), {
      lines = { 'art', 'line' },
    }, 'art')
  end)

  spec.it('reports nil for a failing process or empty output', function()
    stub_process { code = 1, signal = 0, stdout = 'art' }
    expect.equal(render(toilet_renderer), false, 'failed process')
    stub_process { code = 0, signal = 0, stdout = '\n\n' }
    expect.equal(render(toilet_renderer), false, 'empty output')
  end)

  spec.it('is available only when the executable exists', function()
    expect.truthy(
      figure_font_renderer
        .new({ executable = EXISTING_EXECUTABLE, font_flag = '', width_flag = '' })
        .is_available(),
      'existing'
    )
    expect.falsy(
      figure_font_renderer
        .new({ executable = MISSING_EXECUTABLE, font_flag = '', width_flag = '' })
        .is_available(),
      'missing'
    )
  end)
end)
