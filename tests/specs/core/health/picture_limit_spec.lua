local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local expect = require 'harness.assertions'
local health_report = require 'scaled_markdown.core.health.health_report'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'

local STILL_PATTERN = 'show their first frame'
local LABEL_PATTERN = 'pictures need sixel or kitty_placeholder'

---@param protocol GraphicsProtocolEnum
---@param edits_frames boolean
---@return string
local function report(protocol, edits_frames)
  ---@type string[]
  local messages = {}
  for _, level in ipairs { 'start', 'ok', 'warn', 'error' } do
    stub.replace(vim.health, level, function() end)
  end
  stub.replace(
    vim.health,
    'info',
    function(message) messages[#messages + 1] = message end
  )
  stub.replace(terminal_capability, 'protocol', function() return protocol end)
  stub.replace(
    terminal_capability,
    'edits_frames',
    function() return edits_frames end
  )
  health_report.run()
  return table.concat(messages, '\n')
end

spec.describe('health report of pictures', function()
  spec.before_each(function() plugin_session.start { renderer = 'plain' } end)

  spec.it('tells where videos stay still', function()
    local placeholder = GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
    expect.matches(report(placeholder, false), STILL_PATTERN, 'still')
    expect.falsy(report(placeholder, true):find(STILL_PATTERN), 'playing')
    expect.falsy(
      report(GRAPHICS_PROTOCOL_ENUM.SIXEL, false):find(STILL_PATTERN),
      'sixel'
    )
  end)

  spec.it(
    'tells where no picture shows',
    function()
      expect.matches(
        report(GRAPHICS_PROTOCOL_ENUM.NONE, false),
        LABEL_PATTERN,
        'label'
      )
    end
  )
end)
