local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local fake_pictures = require 'helpers.fake_pictures'
local graphics_renderer =
  require 'scaled_markdown.core.text_art.graphics_renderer'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local magick_source = require 'scaled_markdown.core.image.magick_source'
local natural_size = require 'scaled_markdown.core.image.natural_size'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'
local text_art_service =
  require 'scaled_markdown.core.text_art.text_art_service'

local LINE = '# Big ![Logo](big.png) title'
local IMAGE_COL = 6
local ART = fake_pictures.ART
local LARGE_PIXELS = 4000
local SMALL_PIXELS = 20
local HIGHLIGHT = 'PictureId'
---@type string[]
local ART_LINES = { 'one', 'two', 'three', 'four' }
---@type string[]
local MOD_NAMES = { 'heading', 'image', 'html_tag', 'html_block' }

---@type string[]?
local heading_lines = nil

---@param lines string[]
---@param reveal? RevealProps
---@return integer
local function render(lines, reveal)
  plugin_session.start_with_mods(
    MOD_NAMES,
    {},
    { renderer = 'graphics', reveal = reveal }
  )
  local buf = buffer_factory.from_lines(lines)
  plugin_session.render(buf)
  return buf
end

---@param buf integer
---@param row integer
---@return string[]
local function lines_below(buf, row)
  ---@type string[]
  local texts = {}
  for _, entry in ipairs(extmark_reader.on_row(buf, row)) do
    for _, line in ipairs(entry.details.virt_lines or {}) do
      texts[#texts + 1] = extmark_reader.virt_line_string(line)
    end
  end
  return texts
end

---@param buf integer
---@return integer[]
local function row_offsets(buf)
  return vim.tbl_map(
    ---@param placement ImagePlacementProps
    ---@return integer?
    function(placement) return placement.row_offset end,
    image_placement_registry.list(buf)
  )
end

spec.describe('heading pictures below', function()
  ---@type ImageRequestProps[]
  local requests = {}

  spec.before_each(function()
    heading_lines = nil
    requests = fake_pictures.install()
    stub.replace(graphics_renderer, 'is_available', function() return true end)
    stub.replace(magick_source, 'is_available', function() return true end)
    stub.replace(
      natural_size,
      'read',
      ---@param source ImageSourceProps
      function(source)
        local size = source.path:find 'small' and SMALL_PIXELS or LARGE_PIXELS
        return size, size
      end
    )
    stub.replace(
      text_art_service,
      'request',
      function()
        return heading_lines and { lines = heading_lines, renderer = 'toilet' }
      end
    )
  end)

  spec.it('draws a large image under a heading of one line', function()
    local buf = render { LINE, '', 'end' }
    expect.deep_equal(row_offsets(buf), { 1 }, 'under the heading')
    local placement = image_placement_registry.list(buf)[1]
    expect.equal(placement.row, 0, 'on the row of the heading')
    expect.equal(placement.image_id, ART.positioned_image_id, 'picture')
    expect.equal(placement.source.start_col, IMAGE_COL, 'its source')
    expect.equal(#lines_below(buf, 0), ART.rows, 'room for it')
    expect.truthy(
      inlaid_picture_registry.includes(buf, 0, IMAGE_COL),
      'not left to another plugin'
    )
  end)

  spec.it('draws it under all the lines of a scaled heading', function()
    heading_lines = { 'AAA', 'BBB', 'CCC' }
    local buf = render { LINE, '', 'end' }
    expect.deep_equal(row_offsets(buf), { 3 }, 'under the last line')
    expect.equal(#lines_below(buf, 0), 2 + ART.rows, 'heading, then picture')
  end)

  spec.it('stacks several images and leaves the small ones out', function()
    local buf = render {
      '# ![a](big.png) ![s](small.png) <img src="wide.png" width="300">',
      '',
      'end',
    }
    expect.deep_equal(row_offsets(buf), { 1, 1 + ART.rows }, 'one by one')
    for _, request in ipairs(requests) do
      expect.falsy(request.source.path:find 'small', 'small one left out')
    end
    expect.equal(requests[#requests].width_columns, 30, 'width is obeyed')
  end)

  spec.it('writes the picture itself on a placeholder terminal', function()
    stub.replace(
      image_service,
      'request',
      function()
        return vim.tbl_extend(
          'force',
          ART,
          { lines = ART_LINES, highlight = HIGHLIGHT }
        )
      end
    )
    local buf = render { LINE, '', 'end' }
    expect.deep_equal(lines_below(buf, 0), ART_LINES, 'picture rows')
  end)

  spec.it('keeps the picture while the cursor shows the source', function()
    local buf = render({ LINE, '', 'end' }, { cursor_line = true })
    expect.deep_equal(row_offsets(buf), { 1 }, 'drawn')
    expect.equal(#lines_below(buf, 0), ART.rows, 'room for it')
  end)

  spec.it('centers the picture of a centered heading', function()
    local buf = render {
      '<div align="center">',
      '',
      LINE,
      '',
      '</div>',
    }
    local placement = image_placement_registry.list(buf)[1]
    expect.equal(
      placement.col_offset,
      math.floor((vim.api.nvim_win_get_width(0) - ART.columns) / 2),
      'centered'
    )
  end)

  spec.it('hides the source of a heading that is only an image', function()
    local buf = render { '# ![](big.png)', '', 'end' }
    expect.deep_equal(row_offsets(buf), { 1 }, 'drawn')
    expect.truthy(
      extmark_reader.find(buf, extmark_predicates.overlay_on_row(0)),
      'covered'
    )
  end)

  spec.it('claims an image being prepared, but not one that failed', function()
    stub.replace(image_service, 'last_drawn', function() return nil end)
    stub.replace(image_service, 'request', function() return nil end)
    local buf = render { LINE, '', 'end' }
    expect.truthy(
      inlaid_picture_registry.includes(buf, 0, IMAGE_COL),
      'prepared'
    )
    expect.equal(#lines_below(buf, 0), 0, 'nothing yet')
    stub.replace(image_service, 'request', function() return false end)
    buf = render { LINE, '', 'end' }
    expect.falsy(inlaid_picture_registry.includes(buf, 0, IMAGE_COL), 'failed')
  end)
end)
