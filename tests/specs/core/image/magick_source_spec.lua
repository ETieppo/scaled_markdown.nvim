local expect = require 'harness.assertions'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

---@type ImageSourceProps
local SOURCE = { path = '/a.png', reader = 'png', version = '1' }
local BACKGROUND = '#101010'

---@param box ImageBoxProps
---@return string[]
local function read(box)
  return magick_source.read_at_shown_size(SOURCE, box, BACKGROUND)
end

spec.describe('magick_source', function()
  spec.before_each(
    function() plugin_session.start { renderer = 'plain', enabled = false } end
  )

  spec.it('fits a whole picture into its box', function()
    local box =
      { source_key = 'k', is_filled = true, width = 300, height = 400 }
    expect.equal(magick_source.resolve_geometry(box), '300x400', 'geometry')
  end)

  spec.it('only shrinks a picture without a size of its own', function()
    local box =
      { source_key = 'k', is_filled = false, width = 300, height = 400 }
    expect.equal(magick_source.resolve_geometry(box), '300x400>', 'geometry')
  end)

  spec.it(
    'sizes a slice by its width and a wide picture by all of it',
    function()
      ---@type ImageBoxProps
      local box = {
        source_key = 'k',
        is_filled = true,
        width = 300,
        height = 240,
        slice_top = 480,
      }
      expect.equal(magick_source.resolve_geometry(box), '300x', 'slice')
      box.full_width = 900
      expect.equal(magick_source.resolve_geometry(box), '900x', 'wide')
    end
  )

  spec.it('reads the first frame, flattened and resized', function()
    local command =
      read { source_key = 'k', is_filled = true, width = 300, height = 400 }
    expect.contains(command, 'png:/a.png[0]', 'source')
    expect.contains(command, '-flatten', 'flattened')
    expect.contains(command, BACKGROUND, 'background')
    expect.equal(command[#command], '300x400', 'resized last')
  end)

  spec.it('reads a picture that has its size as it is', function()
    local command = read {
      source_key = 'k',
      is_filled = true,
      width = 300,
      height = 400,
      is_sized = true,
    }
    expect.equal(command[#command], 'png:/a.png', 'source last')
    expect.falsy(vim.tbl_contains(command, '-resize'), 'resized')
    expect.falsy(vim.tbl_contains(command, '-flatten'), 'flattened')
  end)
end)
