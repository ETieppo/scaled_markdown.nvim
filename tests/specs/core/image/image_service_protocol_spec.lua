local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local conversion_warning =
  require 'scaled_markdown.core.image.conversion_warning'
local expect = require 'harness.assertions'
local image_animator = require 'scaled_markdown.core.image.image_animator'
local image_service = require 'scaled_markdown.core.image.image_service'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local placeholder_converter =
  require 'scaled_markdown.core.image.placeholder_converter'
local plugin_session = require 'helpers.plugin_session'
local sixel_converter = require 'scaled_markdown.core.image.sixel_converter'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'

local START_WAIT_MS = 1000
local RESULT = { code = 0, signal = 0 }
---@type ImageRequestProps
local REQUEST = {
  source = { path = '/cat.gif', reader = 'gif', version = '1' },
  max_columns = 20,
  max_rows = 20,
  motion = { autoplay = true, loop = true },
}

---@param name string
---@return ImageArtProps
local function build_art(name)
  return {
    positioned_image_id = 1,
    lines = { name },
    columns = 1,
    rows = 1,
    byte_count = 0,
    width = 1,
    height = 1,
  }
end

spec.describe('image_service and the terminal protocol', function()
  ---@type GraphicsProtocolEnum
  local protocol = GRAPHICS_PROTOCOL_ENUM.SIXEL
  ---@type (fun(command: string[], result: vim.SystemCompleted))[]
  local waiting = {}
  local animation_count, warning_count = 0, 0

  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    waiting, animation_count, warning_count = {}, 0, 0
    stub.replace(magick_source, 'is_available', function() return true end)
    stub.replace(
      terminal_capability,
      'protocol',
      function() return protocol end
    )
    stub.replace(
      conversion_process,
      'run_all',
      function(_, on_done) waiting[#waiting + 1] = on_done end
    )
    stub.replace(
      sixel_converter,
      'register',
      function() return build_art 'sixel' end
    )
    stub.replace(
      placeholder_converter,
      'register',
      function() return build_art 'placeholder' end
    )
    stub.replace(
      image_animator,
      'start',
      function() animation_count = animation_count + 1 end
    )
    stub.replace(
      conversion_warning,
      'report',
      function() warning_count = warning_count + 1 end
    )
    image_service.clear_cache()
  end)

  spec.after_each(function() image_service.clear_cache() end)

  ---@param index integer
  local function finish(index)
    vim.wait(START_WAIT_MS, function() return waiting[index] ~= nil end)
    waiting[index]({}, RESULT)
  end

  ---@return string?
  local function drawn_name()
    local art = image_service.request(REQUEST)
    return art and (art.lines or {})[1] or nil
  end

  spec.it('draws pictures with both protocols and no other', function()
    for value, is_available in pairs {
      [GRAPHICS_PROTOCOL_ENUM.SIXEL] = true,
      [GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER] = true,
      [GRAPHICS_PROTOCOL_ENUM.NONE] = false,
    } do
      protocol = value
      expect.equal(image_service.is_available(), is_available, value)
    end
  end)

  spec.it('moves pictures on sixel only', function()
    protocol = GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
    image_service.request(REQUEST)
    finish(1)
    expect.equal(drawn_name(), 'placeholder', 'drawn')
    expect.equal(animation_count, 0, 'still')
    image_service.clear_cache()
    protocol = GRAPHICS_PROTOCOL_ENUM.SIXEL
    image_service.request(REQUEST)
    finish(2)
    expect.equal(drawn_name(), 'sixel', 'drawn on sixel')
    expect.equal(animation_count, 1, 'moving')
  end)

  spec.it('converts again when the terminal turns out another', function()
    protocol = GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER
    image_service.request(REQUEST)
    protocol = GRAPHICS_PROTOCOL_ENUM.SIXEL
    finish(1)
    expect.equal(warning_count, 0, 'not a failure')
    expect.is_nil(drawn_name(), 'asked for again')
    finish(2)
    expect.equal(#waiting, 2, 'second conversion')
    expect.equal(drawn_name(), 'sixel', 'drawn')
  end)
end)
