local expect = require 'harness.assertions'
local fullscreen_drawing =
  require 'scaled_markdown.core.image.fullscreen_drawing'
local fullscreen_view = require 'scaled_markdown.core.image.fullscreen_view'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local image_service = require 'scaled_markdown.core.image.image_service'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

---@type ScreenSizeProps
local SCREEN = { columns = 80, rows = 24 }
---@type CellSizeProps
local CELL_SIZE = { width = 10, height = 20 }
---@type ImageSourceProps
local ENLARGED = { path = '/enlarged.png', reader = 'png', version = '2' }
---@type ImageArtProps
local ART = {
  positioned_image_id = 1,
  columns = 40,
  rows = 12,
  byte_count = 0,
  width = 1,
  height = 1,
}

---@param width integer
---@param height integer
---@return ImageSourceProps
local function write_picture(width, height)
  local path = vim.fn.tempname() .. '.png'
  generated_cache_folder.write_png(path, width, height)
  return { path = path, reader = 'png', version = '1' }
end

---@param picture PlacedPictureProps
---@return FullscreenProps
local function build_fullscreen(picture)
  return {
    buf = vim.api.nvim_get_current_buf(),
    win = vim.api.nvim_get_current_win(),
    picture = picture,
    view = fullscreen_view.new(),
    trail = {},
  }
end

---@param source ImageSourceProps
---@param answer ImageSourceProps|false|nil
---@return FullscreenProps fullscreen
---@return number[] scales
local function build_generated(source, answer)
  ---@type number[]
  local scales = {}
  return build_fullscreen {
    source = source,
    enlarge = function(_, scale)
      scales[#scales + 1] = scale
      return answer
    end,
  },
    scales
end

---@return FullscreenProps
local function build_fitted()
  local fullscreen = build_fullscreen { source = write_picture(100, 100) }
  fullscreen.view.fit_columns = ART.columns
  fullscreen.view.fit_rows = ART.rows
  return fullscreen
end

spec.describe('fullscreen_drawing', function()
  spec.before_each(function()
    stub.replace(terminal_cell_size, 'resolve', function() return CELL_SIZE end)
  end)

  spec.it('keeps a picture that cannot be drawn again', function()
    local source = write_picture(100, 50)
    local drawing =
      fullscreen_drawing.resolve(build_fullscreen { source = source }, SCREEN)
    expect.deep_equal(drawing, { source = source, is_redrawn = false }, 'same')
  end)

  spec.it(
    'draws a generated picture again at the size of the screen',
    function()
      local fullscreen, scales =
        build_generated(write_picture(300, 100), ENLARGED)
      local drawing = fullscreen_drawing.resolve(fullscreen, SCREEN)
      expect.deep_equal(scales, { 2.5 }, 'a quarter step below the fit')
      expect.deep_equal(
        drawing,
        { source = ENLARGED, is_redrawn = true },
        'drawn again'
      )
    end
  )

  spec.it('draws a small picture no more than four times larger', function()
    local fullscreen, scales = build_generated(write_picture(10, 10), ENLARGED)
    fullscreen_drawing.resolve(fullscreen, SCREEN)
    expect.deep_equal(scales, { 4 }, 'largest scale')
  end)

  spec.it('keeps a picture that already fills the screen', function()
    local source = write_picture(800, 480)
    local fullscreen, scales = build_generated(source, ENLARGED)
    local drawing = fullscreen_drawing.resolve(fullscreen, SCREEN)
    expect.deep_equal(scales, {}, 'not drawn again')
    expect.deep_equal(drawing, { source = source, is_redrawn = true }, 'same')
  end)

  spec.it('keeps the picture while the larger one is not made', function()
    local source = write_picture(300, 100)
    local drawing =
      fullscreen_drawing.resolve(build_generated(source, nil), SCREEN)
    expect.deep_equal(drawing, { source = source, is_redrawn = true }, 'same')
  end)

  spec.it('stretches a plain picture over the screen', function()
    local source = write_picture(100, 50)
    local fullscreen = build_fullscreen { source = source, is_drawing = true }
    local request = fullscreen_drawing.build_request(
      fullscreen,
      nil,
      SCREEN,
      { source = source, is_redrawn = false }
    )
    expect.equal(request.width_columns, SCREEN.columns, 'width')
    expect.equal(request.max_columns, SCREEN.columns, 'columns')
    expect.equal(request.max_rows, SCREEN.rows, 'rows')
    expect.truthy(request.is_drawing, 'drawing')
    expect.is_nil(request.roam_rows, 'no roaming')
  end)

  spec.it('leaves a picture drawn again at its own size', function()
    local fullscreen = build_fullscreen { source = ENLARGED }
    local request = fullscreen_drawing.build_request(
      fullscreen,
      nil,
      SCREEN,
      { source = ENLARGED, is_redrawn = true }
    )
    expect.is_nil(request.width_columns, 'width')
    expect.deep_equal(request.source, ENLARGED, 'source')
  end)

  spec.it('asks for the part of the picture a view shows', function()
    local fullscreen = build_fitted()
    local source = fullscreen.picture.source
    ---@type FullscreenFrameProps
    local frame = {
      width_columns = 200,
      columns = SCREEN.columns,
      rows = SCREEN.rows,
      pan = { left_column = 10, full_columns = 200 },
      slice = { top_row = 3, rows = SCREEN.rows },
    }
    local request = fullscreen_drawing.build_request(
      fullscreen,
      frame,
      SCREEN,
      { source = source, is_redrawn = false }
    )
    expect.equal(request.width_columns, 200, 'width')
    expect.deep_equal(request.pan, frame.pan, 'pan')
    expect.deep_equal(request.slice, frame.slice, 'slice')
    expect.equal(request.roam_rows, SCREEN.rows, 'roams')
  end)

  spec.it('makes the views one key away ahead of time', function()
    ---@type ImageRequestProps[]
    local prepared = {}
    stub.replace(
      image_service,
      'prepare',
      ---@param request ImageRequestProps
      function(request)
        prepared[#prepared + 1] = request
        return true
      end
    )
    local fullscreen = build_fitted()
    local source = fullscreen.picture.source
    fullscreen_drawing.prepare_nearby(
      fullscreen,
      SCREEN,
      { source = source, is_redrawn = false }
    )
    expect.at_least(#prepared, 1, 'views')
    expect.truthy(prepared[1].stretch, 'the next zoom first, stretched')
  end)

  spec.it('makes nothing ahead for a picture that plays', function()
    local prepared = stub.spy(image_service, 'prepare')
    local fullscreen = build_fitted()
    fullscreen.picture.motion = { loop = true, autoplay = true }
    fullscreen_drawing.prepare_nearby(
      fullscreen,
      SCREEN,
      { source = fullscreen.picture.source, is_redrawn = false }
    )
    fullscreen_drawing.prepare_nearby(
      build_fullscreen { source = ENLARGED },
      SCREEN,
      { source = ENLARGED, is_redrawn = false }
    )
    expect.equal(#prepared, 0, 'views')
  end)

  spec.it('stretches the size already drawn while a zoom is made', function()
    local fullscreen = build_fitted()
    local zoomed = fullscreen_view.zoom(fullscreen.view, 1, SCREEN)
    fullscreen.view = zoomed --[[@as FullscreenViewProps]]
    fullscreen.drawn_level = 0
    ---@type ImageRequestProps[]
    local requests = {}
    stub.replace(
      image_service,
      'request',
      ---@param request ImageRequestProps
      function(request)
        requests[#requests + 1] = request
        return ART
      end
    )
    local art = fullscreen_drawing.find_stand_in(
      fullscreen,
      SCREEN,
      { source = fullscreen.picture.source, is_redrawn = false }
    )
    expect.equal(art, ART, 'stand-in')
    expect.truthy(requests[1].stretch, 'stretched')
  end)

  spec.it('falls back to a view that was shown before', function()
    local fullscreen = build_fitted()
    local zoomed = fullscreen_view.zoom(fullscreen.view, 1, SCREEN)
    fullscreen.trail = { zoomed }
    stub.replace(image_service, 'request', function() return nil end)
    stub.replace(image_service, 'find', function() return ART end)
    local art = fullscreen_drawing.find_stand_in(
      fullscreen,
      SCREEN,
      { source = fullscreen.picture.source, is_redrawn = false }
    )
    expect.equal(art, ART, 'earlier view')
    stub.replace(image_service, 'find', function() return nil end)
    expect.is_nil(
      fullscreen_drawing.find_stand_in(
        fullscreen,
        SCREEN,
        { source = fullscreen.picture.source, is_redrawn = false }
      ),
      'nothing drawn yet'
    )
  end)
end)
