local INLAY_PICTURE_GENERATOR =
  require 'scaled_markdown.core.image.inlay_picture_generator'
local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@param key string
---@return GenerationJobProps
local function job(key)
  return {
    key = key,
    path = key .. '.png',
    text = 'a.svg',
    options = {
      source = { path = 'a.svg', reader = 'rsvg', version = '1' },
      width = 60,
      height = 40,
      depth = 20,
    },
  }
end

spec.describe('inlay_picture_generator', function()
  spec.it('leaves room below the baseline and keeps transparency', function()
    ---@type string[]
    local used_command = {}
    stub.replace(conversion_process, 'run', function(command, on_done)
      used_command = command
      on_done { code = 0 }
    end)
    ---@type table<string, string>?
    local messages = nil
    INLAY_PICTURE_GENERATOR.run(
      { job 'one' },
      function(message_by_key) messages = message_by_key end
    )
    vim.wait(1000, function() return messages ~= nil end)
    local command = table.concat(used_command, ' ')
    expect.matches(command, '%-background none', 'transparent')
    expect.matches(command, '60x40', 'size')
    expect.matches(
      command,
      '%-gravity south %-splice 0x20 png32:one%.png$',
      'room below'
    )
    expect.deep_equal(messages, {}, 'no failure')
  end)

  spec.it('reports each picture that fails after all of them ran', function()
    stub.replace(conversion_process, 'run', function(command, on_done)
      local is_broken = command[#command]:find 'broken' ~= nil
      on_done { code = is_broken and 1 or 0, stderr = 'cannot read it' }
    end)
    ---@type table<string, string>[]
    local calls = {}
    INLAY_PICTURE_GENERATOR.run(
      { job 'good', job 'broken' },
      function(message_by_key) calls[#calls + 1] = message_by_key end
    )
    vim.wait(1000, function() return #calls > 0 end)
    expect.equal(#calls, 1, 'one answer')
    expect.deep_equal(vim.tbl_keys(calls[1]), { 'broken' }, 'failed picture')
  end)
end)
