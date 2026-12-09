local expect = require 'harness.assertions'
local plugin_session = require 'helpers.plugin_session'
local sixel_converter = require 'scaled_markdown.core.image.sixel_converter'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_image_background =
  require 'scaled_markdown.core.terminal.terminal_image_background'

---@type ImageSourceProps
local SOURCE = { path = '/a.png', reader = 'png', version = '1' }
---@type CellSizeProps
local CELL_SIZE = { width = 10, height = 20 }
local DIRECTORY = '/out'
local BACKGROUND = '#101010'

---@param command string[]
---@param flag string
---@return string[]
local function values_of(command, flag)
  ---@type string[]
  local values = {}
  for index, argument in ipairs(command) do
    if argument == flag then values[#values + 1] = command[index + 1] end
  end
  return values
end

---@param box ImageBoxProps
---@return string[]
local function build(box)
  return sixel_converter.build_command(SOURCE, box, CELL_SIZE, DIRECTORY)
end

spec.describe('sixel_converter', function()
  spec.before_each(
    function() plugin_session.start { renderer = 'plain', enabled = false } end
  )

  spec.it('fits a whole picture into its box', function()
    local command =
      build { source_key = 'k', is_filled = true, width = 300, height = 400 }
    expect.deep_equal(values_of(command, '-resize'), { '300x400' }, 'resize')
    expect.deep_equal(values_of(command, '-crop'), { '300x20' }, 'strips only')
  end)

  spec.it('flattens a picture that is not transparent', function()
    ---@type ImageBoxProps
    local box =
      { source_key = 'k', is_filled = false, width = 300, height = 400 }
    expect.falsy(vim.tbl_contains(build(box), '-alpha'), 'opaque')
    box.is_transparent = true
    local command = table.concat(build(box), ' ')
    expect.matches(command, '%-resize 300x400> %( %+clone %-flatten', 'blend')
    expect.matches(command, '%-compose CopyAlpha %-composite', 'transparent')
  end)

  spec.it('only shrinks a picture without a size of its own', function()
    local command =
      build { source_key = 'k', is_filled = false, width = 300, height = 400 }
    expect.deep_equal(values_of(command, '-resize'), { '300x400>' }, 'resize')
  end)

  spec.it('resizes a slice by its width and cuts its rows out', function()
    local command = build {
      source_key = 'k',
      is_filled = true,
      width = 300,
      height = 240,
      slice_top = 480,
    }
    expect.deep_equal(values_of(command, '-resize'), { '300x' }, 'resize')
    expect.deep_equal(
      values_of(command, '-crop'),
      { '300x240+0+480', '300x20' },
      'slice, then strips'
    )
  end)

  spec.it('cuts the visible columns out of a panned formula', function()
    local command = build {
      source_key = 'k',
      is_filled = false,
      width = 800,
      height = 400,
      full_width = 1200,
      pan_left = 160,
    }
    expect.deep_equal(values_of(command, '-resize'), { '1200x>' }, 'no growth')
    expect.deep_equal(
      values_of(command, '-crop'),
      { '800x400+160+0', '800x20' },
      'visible part, then strips'
    )
  end)

  spec.it('fades the edges that have more behind them', function()
    stub.replace(
      terminal_image_background,
      'resolve',
      function() return BACKGROUND end
    )
    local text = table.concat(
      build {
        source_key = 'k',
        is_filled = false,
        width = 800,
        height = 60,
        full_width = 1200,
        pan_left = 160,
        fade_left = 40,
        fade_right = 40,
      },
      ' '
    )
    local crop_at = text:find('-crop 800x60+160+0', 1, true)
    local left_at = text:find(
      '( -size 60x40 gradient:#101010ff-#10101000 -rotate -90 )'
        .. ' -geometry +0+0 -composite',
      1,
      true
    )
    local right_at = text:find(
      '( -size 60x40 gradient:#10101000-#101010ff -rotate -90 )'
        .. ' -geometry +760+0 -composite',
      1,
      true
    )
    local strips_at = text:find('-crop 800x20', 1, true)
    expect.truthy(left_at, 'left fade')
    expect.truthy(right_at, 'right fade')
    expect.truthy(
      crop_at < left_at and left_at < right_at and right_at < strips_at,
      'after the cut, before the strips'
    )
  end)

  spec.it('leaves the edges of a picture that is all there', function()
    local command = build {
      source_key = 'k',
      is_filled = false,
      width = 800,
      height = 60,
      full_width = 1200,
      pan_left = 0,
    }
    expect.falsy(vim.tbl_contains(command, '-composite'), 'no fade')
  end)

  spec.it('cuts a slice out of a panned diagram', function()
    local command = build {
      source_key = 'k',
      is_filled = true,
      width = 800,
      height = 240,
      slice_top = 480,
      full_width = 1200,
      pan_left = 160,
    }
    expect.deep_equal(values_of(command, '-resize'), { '1200x' }, 'full size')
    expect.deep_equal(
      values_of(command, '-crop'),
      { '800x240+160+480', '800x20' },
      'slice, then strips'
    )
  end)

  spec.it('leaves the colors of a drawing read from its copy', function()
    ---@type ImageBoxProps
    local box = {
      source_key = 'k',
      is_filled = true,
      width = 900,
      height = 400,
      pan_left = 80,
      is_drawing = true,
      is_sized = true,
    }
    expect.equal(#values_of(build(box), '-colors'), 0, 'colors kept')
    box.fade_left = 40
    expect.equal(#values_of(build(box), '-colors'), 1, 'a fade adds colors')
    box.fade_left = nil
    box.is_sized = nil
    expect.equal(#values_of(build(box), '-colors'), 1, 'read from its file')
    box.is_sized = true
    box.is_drawing = nil
    expect.equal(#values_of(build(box), '-colors'), 1, 'a photo')
  end)

  spec.it('writes one picture and no strips for a view that roams', function()
    local command = build {
      source_key = 'k',
      is_filled = true,
      width = 900,
      height = 400,
      slice_top = 100,
      pan_left = 80,
      roam_height = 400,
    }
    expect.equal(command[#command], 'sixel:/out/whole.six', 'the picture')
    expect.equal(#values_of(command, '-write'), 0, 'no strips')
    expect.deep_equal(values_of(command, '-crop'), { '900x400+80+100' }, 'cut')
  end)

  spec.it('stretches a part to the size it is shown at', function()
    local command = build {
      source_key = 'k',
      is_filled = true,
      width = 720,
      height = 320,
      slice_top = 100,
      pan_left = 80,
      stretch_width = 900,
      stretch_height = 400,
    }
    expect.deep_equal(
      values_of(command, '-sample'),
      { '900x400!' },
      'stretched'
    )
    expect.deep_equal(
      values_of(command, '-crop'),
      { '720x320+80+100', '900x20' },
      'the part, then strips of the stretched picture'
    )
  end)
end)
