local GRAPHICS_PROTOCOL_ENUM =
  require 'scaled_markdown.core.enums.graphics_protocol_enum'
local conversion_process =
  require 'scaled_markdown.core.image.conversion_process'
local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local image_animator = require 'scaled_markdown.core.image.image_animator'
local image_service = require 'scaled_markdown.core.image.image_service'
local kitty_frame = require 'scaled_markdown.core.terminal.kitty_frame'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local placeholder_converter =
  require 'scaled_markdown.core.image.placeholder_converter'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local temporary_directory =
  require 'scaled_markdown.core.file.temporary_directory'
local terminal_capability =
  require 'scaled_markdown.core.terminal.terminal_capability'

local START_WAIT_MS = 1000
---@type CellSizeProps
local CELL_SIZE = { width = 10, height = 20 }
---@type ImageRequestProps
local REQUEST = {
  source = { path = '/cat.gif', reader = 'gif', version = '1' },
  max_columns = 20,
  max_rows = 20,
  motion = { autoplay = true, loop = true },
}

---@param directory string
local function write_picture(directory)
  generated_cache_folder.write_png(directory .. '/picture.png', 30, 40)
  vim.fn.writefile({ '25 33' }, directory .. '/size.txt', 'b')
end

---@return string
local function make_picture()
  local directory = vim.fn.tempname()
  write_picture(directory)
  return directory
end

spec.describe('moving pictures drawn with placeholders', function()
  ---@type ImageAnimatorProps[]
  local started = {}

  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    started = {}
    stub.replace(kitty_graphics_protocol, 'transmit_png', function() end)
    stub.replace(magick_source, 'is_available', function() return true end)
    stub.replace(
      terminal_capability,
      'protocol',
      function() return GRAPHICS_PROTOCOL_ENUM.KITTY_PLACEHOLDER end
    )
    stub.replace(
      image_animator,
      'start',
      ---@param props ImageAnimatorProps
      function(props) started[#started + 1] = props end
    )
    local directory = ''
    stub.replace(temporary_directory, 'create', function()
      directory = make_picture()
      return directory
    end)
    stub.replace(
      conversion_process,
      'run_all',
      function(_, on_done) on_done({}, { code = 0, signal = 0 }) end
    )
    image_service.clear_cache()
  end)

  spec.after_each(function() image_service.clear_cache() end)

  ---@param edits_frames boolean
  ---@return ImageArtProps
  local function draw(edits_frames)
    stub.replace(
      terminal_capability,
      'edits_frames',
      function() return edits_frames end
    )
    image_service.request(REQUEST)
    vim.wait(
      START_WAIT_MS,
      function() return image_service.find(REQUEST) ~= nil end
    )
    return assert(image_service.find(REQUEST))
  end

  spec.it('play by editing the picture that was sent', function()
    local art = draw(true)
    expect.equal(#started, 1, 'started')
    local encode = started[1].encode
    expect.equal(encode.image_id, art.transmitted_image_id, 'same picture')
    expect.equal(encode.background, 'none', 'transparent')
    expect.equal(encode.width, 25, 'width without the padding')
    expect.equal(encode.height, 33, 'height without the padding')
  end)

  spec.it('stay still where the terminal cannot edit them', function()
    local art = draw(false)
    expect.equal(#started, 0, 'still')
    local image =
      assert(graphics_image_registry.positioned(art.positioned_image_id))
    expect.equal(image.payload, '', 'nothing more to send')
  end)

  spec.it('keep their first frame to draw the icon over it', function()
    local art =
      assert(placeholder_converter.register(make_picture(), CELL_SIZE, true))
    local image =
      assert(graphics_image_registry.positioned(art.positioned_image_id))
    expect.deep_equal(
      { kitty_frame.read(image.payload) },
      { art.transmitted_image_id, 25, 33 },
      'frame'
    )
    expect.equal(image.shown_payload, image.payload, 'already on screen')
    expect.equal(art.byte_count, 30 * 40 * 4 + #image.payload, 'bytes')
  end)
end)
