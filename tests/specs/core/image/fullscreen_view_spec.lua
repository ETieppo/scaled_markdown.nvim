local expect = require 'harness.assertions'
local fullscreen_view = require 'scaled_markdown.core.image.fullscreen_view'
local spec = require 'harness.spec'

---@type ScreenSizeProps
local SCREEN = { columns = 100, rows = 40 }

---@param native_columns? integer
---@return FullscreenViewProps
local function build_fitted(native_columns)
  local view = fullscreen_view.new()
  view.fit_columns = 80
  view.fit_rows = 40
  view.native_columns = native_columns
  return view
end

---@param view FullscreenViewProps
---@param steps integer
---@return FullscreenViewProps
local function zoom(view, steps)
  return fullscreen_view.zoom(view, steps, SCREEN) --[[@as FullscreenViewProps]]
end

spec.describe('fullscreen_view', function()
  spec.it('starts fitted, with nothing to ask for', function()
    local view = build_fitted()
    expect.truthy(fullscreen_view.is_fitted(view), 'fitted')
    expect.is_nil(fullscreen_view.frame(view, SCREEN), 'frame')
    expect.is_nil(fullscreen_view.zoom(view, -1, SCREEN), 'nothing smaller')
    expect.is_nil(fullscreen_view.move(view, 8, 4, SCREEN), 'nowhere to go')
  end)

  spec.it(
    'does not zoom a picture it has not measured',
    function()
      expect.is_nil(
        fullscreen_view.zoom(fullscreen_view.new(), 1, SCREEN),
        'zoom'
      )
    end
  )

  spec.it('grows by a quarter and stays on the middle', function()
    local view = zoom(build_fitted(), 1)
    expect.deep_equal(fullscreen_view.frame(view, SCREEN), {
      width_columns = 100,
      columns = 100,
      rows = 40,
      slice = { top_row = 5, rows = 40 },
    }, 'taller than the screen, as wide as it')
    view = zoom(view, 1)
    expect.deep_equal(fullscreen_view.frame(view, SCREEN), {
      width_columns = 125,
      columns = 100,
      rows = 40,
      pan = { left_column = 13, full_columns = 125 },
      slice = { top_row = 11, rows = 40 },
    }, 'larger than the screen both ways')
  end)

  spec.it('moves inside the picture and stops at its edges', function()
    local view = zoom(build_fitted(), 2)
    local moved = fullscreen_view.move(view, 8, -4, SCREEN) --[[@as FullscreenViewProps]]
    expect.equal(moved.left_column, 21, 'right')
    expect.equal(moved.top_row, 7, 'up')
    moved = fullscreen_view.move(moved, 900, 900, SCREEN) --[[@as FullscreenViewProps]]
    expect.equal(moved.left_column, 25, 'right edge')
    expect.equal(moved.top_row, 23, 'bottom edge')
    expect.is_nil(fullscreen_view.move(moved, 8, 4, SCREEN), 'at the corner')
    expect.equal(view.left_column, 13, 'the view it came from is unchanged')
  end)

  spec.it('zooms back out to the fitted picture', function()
    local view = zoom(zoom(build_fitted(), 3), -9)
    expect.truthy(fullscreen_view.is_fitted(view), 'fitted')
    expect.equal(view.left_column, 0, 'left')
    expect.equal(view.top_row, 0, 'top')
  end)

  spec.it('grows to four times the fitted size', function()
    local view = zoom(build_fitted(), 99)
    local frame = fullscreen_view.frame(view, SCREEN) --[[@as FullscreenFrameProps]]
    expect.at_least(frame.width_columns, 80 * 4, 'at least four times')
    expect.is_nil(fullscreen_view.zoom(view, 1, SCREEN), 'no further')
  end)

  spec.it(
    'grows to the size of a picture with more pixels than that',
    function()
      local view = zoom(build_fitted(800), 99)
      local frame = fullscreen_view.frame(view, SCREEN) --[[@as FullscreenFrameProps]]
      expect.at_least(frame.width_columns, 800, 'every pixel')
    end
  )

  spec.describe('preview', function()
    spec.it('is the same part of a smaller size, stretched', function()
      local view = zoom(build_fitted(), 1)
      expect.deep_equal(fullscreen_view.preview(view, 0, SCREEN), {
        width_columns = 80,
        columns = 80,
        rows = 32,
        slice = { top_row = 4, rows = 32 },
        stretch = { columns = 100, rows = 40 },
      }, 'four fifths of the rows of the fitted picture')
    end)

    spec.it('is a larger part of a larger size, shrunk', function()
      local view = zoom(build_fitted(), 1)
      expect.deep_equal(fullscreen_view.preview(view, 2, SCREEN), {
        width_columns = 125,
        columns = 125,
        rows = 50,
        slice = { top_row = 6, rows = 50 },
        stretch = { columns = 100, rows = 40 },
      }, 'five fourths of the rows')
    end)

    spec.it('cuts both ways out of a size wider than the part', function()
      local view = zoom(build_fitted(), 3)
      local frame = fullscreen_view.preview(view, 2, SCREEN) --[[@as FullscreenFrameProps]]
      expect.deep_equal(
        frame.pan,
        { left_column = 22, full_columns = 125 },
        'columns'
      )
      expect.equal(frame.columns, 80, 'four fifths of the screen')
      expect.equal(frame.slice.rows, 32, 'rows')
    end)

    spec.it('is not needed for the size that is drawn', function()
      local view = zoom(build_fitted(), 2)
      expect.is_nil(fullscreen_view.preview(view, 2, SCREEN), 'same size')
      expect.is_nil(
        fullscreen_view.preview(fullscreen_view.new(), 2, SCREEN),
        'not measured'
      )
    end)
  end)
end)
