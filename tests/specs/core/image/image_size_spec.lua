local expect = require 'harness.assertions'
local image_size = require 'scaled_markdown.core.image.image_size'
local spec = require 'harness.spec'

local MAX_COLUMNS = 80

spec.describe('image_size', function()
  spec.it('converts css pixel widths at ten pixels per column', function()
    expect.equal(image_size.parse_width('750', MAX_COLUMNS), 75, 'bare')
    expect.equal(image_size.parse_width('300px', MAX_COLUMNS), 30, 'px')
  end)

  spec.it(
    'converts percentage widths against the available columns',
    function()
      expect.equal(image_size.parse_width('50%', MAX_COLUMNS), 40, 'percent')
    end
  )

  spec.it('ignores widths it cannot read', function()
    expect.is_nil(image_size.parse_width('auto', MAX_COLUMNS), 'auto')
    expect.is_nil(image_size.parse_width(nil, MAX_COLUMNS), 'absent')
  end)

  spec.it('reads a height in css pixels only', function()
    expect.equal(image_size.parse_height '40', 40, 'bare')
    expect.equal(image_size.parse_height '40px', 40, 'px')
    expect.is_nil(image_size.parse_height '50%', 'percent')
    expect.is_nil(image_size.parse_height '0', 'zero')
    expect.is_nil(image_size.parse_height(nil), 'absent')
  end)

  spec.it('sizes a slice by its rows and keys it apart', function()
    ---@type ImageRequestProps
    local request = {
      source = { path = '/a.png', reader = 'png', version = '1' },
      max_columns = MAX_COLUMNS,
      max_rows = 40,
      width_columns = 30,
    }
    ---@type CellSizeProps
    local cell_size = { width = 10, height = 20 }
    local whole = image_size.resolve_box(request, cell_size)
    request.slice = { top_row = 15, rows = 12 }
    local slice = image_size.resolve_box(request, cell_size)
    expect.is_nil(whole.slice_top, 'whole picture')
    expect.equal(whole.height, 800, 'whole height')
    expect.equal(slice.width, 300, 'width')
    expect.equal(slice.height, 240, 'height')
    expect.equal(slice.slice_top, 300, 'top')
    expect.truthy(slice.is_filled, 'filled')
    expect.truthy(slice.source_key ~= whole.source_key, 'own key')
    request.slice = { top_row = 27, rows = 12 }
    expect.truthy(
      image_size.resolve_box(request, cell_size).source_key ~= slice.source_key,
      'one key per slice'
    )
  end)

  spec.it('keys a transparent picture apart', function()
    ---@type ImageRequestProps
    local request = {
      source = { path = '/a.png', reader = 'png', version = '1' },
      max_columns = MAX_COLUMNS,
      max_rows = 40,
    }
    ---@type CellSizeProps
    local cell_size = { width = 10, height = 20 }
    local opaque = image_size.resolve_box(request, cell_size)
    request.is_transparent = true
    local transparent = image_size.resolve_box(request, cell_size)
    expect.falsy(opaque.is_transparent, 'opaque')
    expect.truthy(transparent.is_transparent, 'transparent')
    expect.truthy(transparent.source_key ~= opaque.source_key, 'own key')
  end)

  spec.it('keeps a panned picture at its full width', function()
    ---@type ImageRequestProps
    local request = {
      source = { path = '/a.png', reader = 'png', version = '1' },
      max_columns = MAX_COLUMNS,
      max_rows = 40,
      pan = { left_column = 16, full_columns = 120 },
    }
    local box = image_size.resolve_box(request, { width = 10, height = 20 })
    expect.equal(box.width, 800, 'the columns there is room for')
    expect.equal(box.full_width, 1200, 'full width')
    expect.equal(box.pan_left, 160, 'left edge')
    expect.falsy(box.is_filled, 'a formula is not stretched')
    expect.equal(box.fade_left, 40, 'more on the left')
    expect.equal(box.fade_right, 40, 'more on the right')
    request.pan = { left_column = 0, full_columns = 120 }
    local first = image_size.resolve_box(request, { width = 10, height = 20 })
    expect.is_nil(first.fade_left, 'nothing on the left at the start')
    expect.equal(first.fade_right, 40, 'more on the right at the start')
    request.pan = { left_column = 40, full_columns = 120 }
    local last = image_size.resolve_box(request, { width = 10, height = 20 })
    expect.equal(last.fade_left, 40, 'more on the left at the end')
    expect.is_nil(last.fade_right, 'nothing on the right at the end')
    request.pan = { left_column = 16, full_columns = 120 }
    request.pan = { left_column = 24, full_columns = 120 }
    expect.truthy(
      image_size.resolve_box(request, { width = 10, height = 20 }).source_key
        ~= box.source_key,
      'one key per position'
    )
  end)

  spec.it('does not fade a view that roams, and keys it apart', function()
    ---@type ImageRequestProps
    local request = {
      source = { path = '/a.png', reader = 'png', version = '1' },
      max_columns = 80,
      max_rows = 40,
      width_columns = 120,
      pan = { left_column = 16, full_columns = 120 },
      slice = { top_row = 4, rows = 40 },
    }
    local shown = image_size.resolve_box(request, { width = 10, height = 20 })
    request.roam_rows = 40
    request.is_drawing = true
    local roaming = image_size.resolve_box(request, { width = 10, height = 20 })
    expect.equal(roaming.roam_height, 800, 'the screen it roams over')
    expect.is_nil(roaming.fade_left, 'no fade on the left')
    expect.is_nil(roaming.fade_right, 'no fade on the right')
    expect.truthy(roaming.is_drawing, 'a drawing')
    expect.truthy(roaming.source_key ~= shown.source_key, 'its own key')
  end)

  spec.it('sizes a stretched part and keys it apart', function()
    ---@type ImageRequestProps
    local request = {
      source = { path = '/a.png', reader = 'png', version = '1' },
      max_columns = 64,
      max_rows = 32,
      width_columns = 120,
      pan = { left_column = 16, full_columns = 120 },
      slice = { top_row = 4, rows = 32 },
      roam_rows = 40,
    }
    local part = image_size.resolve_box(request, { width = 10, height = 20 })
    request.stretch = { columns = 80, rows = 40 }
    local box = image_size.resolve_box(request, { width = 10, height = 20 })
    expect.equal(box.width, 640, 'the part')
    expect.equal(box.height, 640, 'its rows')
    expect.equal(box.stretch_width, 800, 'shown width')
    expect.equal(box.stretch_height, 800, 'shown height')
    expect.truthy(box.source_key ~= part.source_key, 'its own key')
  end)
end)
