local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local expect = require 'harness.assertions'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'
local terminal_query = require 'scaled_markdown.core.terminal.terminal_query'

---@param identity TerminalIdentityProps
---@param protocol? GraphicsProtocolEnum
---@param is_inside_tmux? boolean
---@return boolean
local function edits_frames(identity, protocol, is_inside_tmux)
  stub.replace(terminal_query, 'identity', function() return identity end)
  stub.replace(
    terminal_capability,
    'detect',
    function()
      return {
        protocol = protocol or GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER,
        is_inside_tmux = is_inside_tmux == true,
      }
    end
  )
  return terminal_capability.edits_frames()
end

spec.describe('frames of a moving picture', function()
  spec.it('play where the terminal edits the picture it shows', function()
    expect.truthy(edits_frames { name = 'kitty', version = '0.51.1' }, 'kitty')
    expect.truthy(edits_frames {}, 'kitty, not answered yet')
    expect.truthy(
      edits_frames { name = 'ghostty', version = '1.4.0' },
      'ghostty'
    )
  end)

  spec.it('stay still where it does not', function()
    for _, version in ipairs { '1.3.1', '1.2.0-dev+abc1234' } do
      expect.falsy(
        edits_frames { name = 'ghostty', version = version },
        version
      )
    end
    expect.falsy(edits_frames { name = 'ghostty' }, 'unknown version')
    expect.falsy(
      edits_frames({ name = 'WezTerm' }, GRAPHICS_PROTOCOL_ENUM.SIXEL),
      'sixel'
    )
    expect.falsy(
      edits_frames({}, GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER, true),
      'tmux'
    )
  end)

  spec.it('only count as still where a still picture shows', function()
    edits_frames { name = 'ghostty', version = '1.3.1' }
    expect.truthy(terminal_capability.keeps_pictures_still(), 'old ghostty')
    edits_frames { name = 'kitty', version = '0.51.1' }
    expect.falsy(terminal_capability.keeps_pictures_still(), 'kitty')
    for _, protocol in ipairs {
      GRAPHICS_PROTOCOL_ENUM.SIXEL,
      GRAPHICS_PROTOCOL_ENUM.NONE,
    } do
      edits_frames({}, protocol)
      expect.falsy(terminal_capability.keeps_pictures_still(), protocol)
    end
  end)
end)
