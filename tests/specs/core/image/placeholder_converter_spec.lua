local expect = require 'harness.assertions'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local placeholder_converter =
  require 'scaled_markdown.core.image.placeholder_converter'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

---@type ImageSourceProps
local SOURCE = { path = '/a.png', reader = 'png', version = '1' }
---@type CellSizeProps
local CELL_SIZE = { width = 10, height = 20 }
local PICTURE_FILE = 'picture.png'

---@param box table<string, any>
---@return string
local function build(box)
  ---@type ImageBoxProps
  local whole_box = vim.tbl_extend(
    'force',
    { source_key = 'k', is_filled = true, width = 300, height = 400 },
    box
  )
  return table.concat(
    placeholder_converter.build_command(SOURCE, whole_box, CELL_SIZE, '/out'),
    ' '
  )
end

spec.describe('placeholder_converter', function()
  ---@type KittyPngProps[]
  local transmitted = {}

  spec.before_each(function()
    plugin_session.start { renderer = 'plain', enabled = false }
    transmitted = {}
    stub.replace(
      kitty_graphics_protocol,
      'transmit_png',
      ---@param picture KittyPngProps
      function(picture) transmitted[#transmitted + 1] = picture end
    )
  end)

  spec.it('writes one transparent picture that fills whole cells', function()
    local command = build {}
    expect.matches(command, '%-background none', 'transparent')
    expect.matches(
      command,
      '%-extent %%%[fx:ceil%(w/10%.0+%)%*10%.0+%]x%%%[fx:ceil%(h/20%.0+%)%*20%.0+%]',
      'whole cells'
    )
    expect.matches(command, 'png32:/out/picture%.png$', 'target')
    expect.falsy(command:find('sixel:', 1, true), 'no sixel')
  end)

  spec.it(
    'keeps the transparency the picture came with',
    function()
      expect.equal(build { is_transparent = true }, build {}, 'same command')
    end
  )

  spec.it('cuts a slice out and stretches a preview', function()
    expect.matches(build { slice_top = 40 }, '%-crop 300x400%+0%+40', 'slice')
    expect.matches(
      build { stretch_width = 600, stretch_height = 800 },
      '%-sample 600x800!',
      'preview'
    )
  end)

  spec.it('sends the picture and draws it with placeholder text', function()
    local directory = vim.fn.tempname()
    generated_cache_folder.write_png(directory .. '/' .. PICTURE_FILE, 30, 40)
    local art = assert(placeholder_converter.register(directory, CELL_SIZE))
    expect.equal(art.columns, 3, 'columns')
    expect.equal(art.rows, 2, 'rows')
    expect.equal(#(art.lines or {}), 2, 'a line per row')
    expect.equal(art.byte_count, 30 * 40 * 4, 'decoded size')
    expect.truthy(art.highlight, 'highlight')
    expect.equal(#transmitted, 1, 'sent once')
    expect.equal(transmitted[1].image_id, art.transmitted_image_id, 'same id')
    expect.equal(transmitted[1].columns, 3, 'sent columns')
    expect.equal(transmitted[1].rows, 2, 'sent rows')
  end)

  spec.it('fails without a picture', function()
    expect.is_nil(
      placeholder_converter.register(vim.fn.tempname(), CELL_SIZE),
      'art'
    )
    expect.equal(#transmitted, 0, 'nothing sent')
  end)
end)
