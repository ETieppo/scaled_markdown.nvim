local expect = require 'harness.assertions'
local fake_pictures = require 'helpers.fake_pictures'
local generated_cache_folder = require 'helpers.generated_cache_folder'
local image_service = require 'scaled_markdown.core.image.image_service'
local inline_picture = require 'scaled_markdown.core.image.inline_picture'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local terminal_cell_size =
  require 'scaled_markdown.core.terminal.terminal_cell_size'

local CELL_SIZE = { width = 10, height = 25 }
local PICTURE_WIDTH = 40
local ONE_ROW_HEIGHT = 35
local TALL_HEIGHT = 36
local MAX_COLUMNS = 20
local MAX_ROWS = 8

---@param height integer
---@return ImageSourceProps
local function write_source(height)
  local path = vim.fn.tempname() .. '.png'
  generated_cache_folder.write_png(path, PICTURE_WIDTH, height)
  return { path = path, reader = 'png', version = '0' }
end

---@param rows integer
local function draw_rows(rows)
  stub.replace(
    image_service,
    'request',
    function()
      return vim.tbl_extend('force', fake_pictures.ART, { rows = rows })
    end
  )
end

spec.describe('inline_picture', function()
  spec.before_each(function()
    fake_pictures.install()
    stub.replace(terminal_cell_size, 'resolve', function() return CELL_SIZE end)
  end)

  spec.it('fits a picture a little taller than a row into the row', function()
    draw_rows(1)
    expect.truthy(
      inline_picture.load(1, write_source(ONE_ROW_HEIGHT), MAX_COLUMNS),
      'picture'
    )
  end)

  spec.it('lets what is behind the picture show', function()
    ---@type ImageRequestProps[]
    local requests = {}
    stub.replace(image_service, 'request', function(request)
      requests[#requests + 1] = request
      return nil
    end)
    inline_picture.load(1, write_source(ONE_ROW_HEIGHT), MAX_COLUMNS)
    expect.truthy(requests[1].is_transparent, 'transparent')
  end)

  spec.it('leaves a tall picture to the text', function()
    draw_rows(2)
    expect.is_nil(
      inline_picture.load(1, write_source(TALL_HEIGHT), MAX_COLUMNS),
      'picture'
    )
  end)

  spec.it('draws a tall picture where rows are allowed', function()
    draw_rows(2)
    expect.truthy(
      inline_picture.load(1, write_source(TALL_HEIGHT), MAX_COLUMNS, MAX_ROWS),
      'picture'
    )
  end)

  spec.it('leaves a wide picture to the text', function()
    draw_rows(1)
    expect.is_nil(
      inline_picture.load(1, write_source(ONE_ROW_HEIGHT), 1),
      'picture'
    )
  end)

  spec.it('draws nothing while the picture is being made', function()
    expect.is_nil(inline_picture.load(1, nil, MAX_COLUMNS), 'pending')
    expect.is_nil(inline_picture.load(1, false, MAX_COLUMNS), 'failed')
  end)
end)
