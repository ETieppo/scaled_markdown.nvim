local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local generated_picture = require 'scaled_markdown.core.image.generated_picture'
local spec = require 'harness.spec'

local SETTLE_MS = 10
local WAIT_MS = 80

---@param name string
---@param message? string
---@return PictureGeneratorProps generator
---@return GenerationJobProps[][] runs
local function new_generator(name, message)
  ---@type GenerationJobProps[][]
  local runs = {}
  ---@type PictureGeneratorProps
  local generator = {
    name = name,
    version = '1',
    settle_ms = SETTLE_MS,
    run = function(jobs, on_done)
      runs[#runs + 1] = jobs
      ---@type table<string, string>
      local message_by_key = {}
      for _, job in ipairs(jobs) do
        if message then
          message_by_key[job.key] = message
        else
          generated_cache_folder.write_png(job.path, 10, 10)
        end
      end
      on_done(message_by_key)
    end,
  }
  return generator, runs
end

spec.describe('generated_picture', function()
  spec.before_each(function()
    generated_cache_folder.install()
    generated_picture.clear_failures()
  end)

  spec.it('generates a picture once and then hands out its file', function()
    local buf = buffer_factory.from_lines { '$$x^2$$' }
    local generator, runs = new_generator 'once'
    local ready_count = 0
    generated_picture.set_ready_listener(
      function() ready_count = ready_count + 1 end
    )
    ---@type GeneratedPictureRequestProps
    local request = {
      buf = buf,
      generator = generator,
      text = 'x^2',
      key_parts = { '#ffffff' },
      options = { is_inline = false },
    }
    expect.is_nil(generated_picture.request(request), 'pending')
    expect.is_nil(generated_picture.request(request), 'still pending')
    vim.wait(WAIT_MS)
    expect.equal(#runs, 1, 'runs')
    expect.deep_equal(runs[1][1].options, { is_inline = false }, 'options')
    expect.equal(ready_count, 1, 'ready')
    local source = generated_picture.request(request) --[[@as ImageSourceProps]]
    expect.equal(source.reader, 'png', 'reader')
    expect.truthy(vim.uv.fs_stat(source.path), 'file')
    expect.is_nil(
      generated_picture.request(
        vim.tbl_extend('force', request, { key_parts = { '#000000' } })
      ),
      'another color is another picture'
    )
  end)

  spec.it('remembers a failure until the caches are cleared', function()
    local buf = buffer_factory.from_lines { '$$\\frac{$$' }
    local generator, runs = new_generator('failing', 'Unexpected end of input')
    ---@type GeneratedPictureRequestProps
    local request = { buf = buf, generator = generator, text = '\\frac{' }
    expect.is_nil(generated_picture.request(request), 'pending')
    vim.wait(WAIT_MS)
    local source, message = generated_picture.request(request)
    expect.equal(source, false, 'failed')
    expect.equal(message, 'Unexpected end of input', 'message')
    vim.wait(WAIT_MS)
    expect.equal(#runs, 1, 'not tried again')
    generated_picture.clear_failures()
    expect.is_nil(generated_picture.request(request), 'tried again')
  end)
end)
