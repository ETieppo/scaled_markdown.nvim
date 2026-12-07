local environment = require 'helpers.environment'
local expect = require 'harness.assertions'
local motion_encoding = require 'helpers.motion_encoding'
local process_runner = require 'scaled_markdown.core.text_art.process_runner'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type string[]
local TOOLS = { 'magick' }
local HUGE_CANVAS = '5000x5000+0+0'

local function skip_without_tools()
  spec.skip_unless(
    environment.has_executables(TOOLS),
    environment.missing_reason(TOOLS)
  )
end

spec.describe('animated_image_frames', function()
  spec.it('encodes each frame of an animated GIF with its delay', function()
    skip_without_tools()
    local path = vim.fn.tempname() .. '.gif'
    vim
      .system({
        'magick',
        '-delay',
        '20',
        '-size',
        ('%dx%d'):format(motion_encoding.WIDTH, motion_encoding.HEIGHT),
        'xc:red',
        'xc:blue',
        'xc:green',
        path,
      })
      :wait()
    local motion =
      motion_encoding.encode(motion_encoding.props(path, 'gif', false))
    vim.fn.delete(path)
    expect.truthy(motion, 'encoded')
    expect.equal(motion and #motion.frames, 3, 'frames')
    expect.deep_equal(motion and motion.delays_ms, { 200, 200, 200 }, 'delays')
    expect.matches(
      motion and motion.frames[1] or '',
      ('"1;1;%d;%d'):format(motion_encoding.WIDTH, motion_encoding.HEIGHT),
      'frame size'
    )
  end)

  spec.it('keeps an animation still when it is too large to read', function()
    skip_without_tools()
    local path = vim.fn.tempname() .. '.gif'
    local made = vim
      .system({
        'magick',
        '-delay',
        '20',
        '-size',
        '10x10',
        'xc:red',
        'xc:blue',
        '-set',
        'page',
        HUGE_CANVAS,
        path,
      })
      :wait()
    expect.equal(made.code, 0, 'test animation made')
    local motion, outcome =
      motion_encoding.encode(motion_encoding.props(path, 'gif', false))
    vim.fn.delete(path)
    expect.is_nil(motion, 'stays still')
    expect.truthy(outcome.is_done, 'answered')
  end)

  spec.it('converts nothing more for a picture of one frame', function()
    skip_without_tools()
    local path = vim.fn.tempname() .. '.gif'
    vim.system({ 'magick', '-size', '10x10', 'xc:red', path }):wait()
    local run_async = process_runner.run_async
    local run_count = 0
    stub.replace(process_runner, 'run_async', function(...)
      run_count = run_count + 1
      run_async(...)
    end)
    local motion =
      motion_encoding.encode(motion_encoding.props(path, 'gif', false))
    vim.fn.delete(path)
    expect.is_nil(motion, 'stays still')
    expect.equal(run_count, 1, 'only measured')
  end)
end)
