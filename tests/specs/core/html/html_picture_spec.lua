local buffer_factory = require 'helpers.buffer_factory'
local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local image_placement_registry =
  require 'scaled_markdown.core.render.image_placement_registry'
local image_service = require 'scaled_markdown.core.image.image_service'
local image_source = require 'scaled_markdown.core.image.image_source'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local DARK_SOURCE =
  '<source media="(prefers-color-scheme: dark)" srcset="dark.png 1x, big.png 2x">'
local LIGHT_IMAGE = '<img src="light.png">'
local TEXT_WIDTH = 40
---@type ImageArtProps
local ART = {
  positioned_image_id = 7,
  columns = 10,
  rows = 4,
  byte_count = 0,
  width = 100,
  height = 80,
}

---@type ImageRequestProps[]
local requests = {}

---@param lines string[]
---@param background? string
---@return integer
local function render(lines, background)
  vim.o.background = background or 'dark'
  plugin_session.start_with_mods(
    { 'html_block', 'html_tag' },
    {},
    { max_width = TEXT_WIDTH }
  )
  local buf = buffer_factory.from_lines(lines)
  requests = {}
  plugin_session.render(buf)
  return buf
end

---@return string[]
local function drawn_paths()
  return vim.tbl_map(
    ---@param request ImageRequestProps
    ---@return string
    function(request) return request.source.path end,
    requests
  )
end

spec.describe('html picture', function()
  spec.before_each(function()
    stub.replace(image_service, 'is_available', function() return true end)
    stub.replace(
      image_source,
      'resolve',
      ---@param src string
      function(_, src) return { path = src, reader = 'png', version = '0' } end
    )
    stub.replace(
      image_service,
      'request',
      ---@param request ImageRequestProps
      function(request)
        requests[#requests + 1] = request
        return ART
      end
    )
  end)

  spec.it('draws the source of the current theme', function()
    local lines = { '<picture>', DARK_SOURCE, LIGHT_IMAGE, '</picture>' }
    render(lines, 'dark')
    expect.deep_equal(drawn_paths(), { 'dark.png' }, 'dark')
    render(lines, 'light')
    expect.deep_equal(drawn_paths(), { 'light.png' }, 'light')
  end)

  spec.it('ignores a source with any other media condition', function()
    render {
      '<picture>',
      '<source media="(max-width: 600px)" srcset="small.png">',
      '<source media="(prefers-color-scheme: dark) and (max-width: 600px)" srcset="small-dark.png">',
      LIGHT_IMAGE,
      '</picture>',
    }
    expect.deep_equal(drawn_paths(), { 'light.png' }, 'fallback')
  end)

  spec.it('keeps a source inside its own picture', function()
    render {
      '<div>',
      '<picture>',
      DARK_SOURCE,
      LIGHT_IMAGE,
      '</picture>',
      '<img src="other.png">',
      '</div>',
    }
    expect.deep_equal(drawn_paths(), { 'dark.png', 'other.png' }, 'paths')
  end)

  spec.it('draws a picture written on one line', function()
    render { '<picture>' .. DARK_SOURCE .. LIGHT_IMAGE .. '</picture>' }
    expect.deep_equal(drawn_paths(), { 'dark.png' }, 'paths')
  end)

  spec.it('draws and centers an image wrapped on its own line', function()
    local buf = render { '  <p align="center"><img src="a.png"></p>' }
    local placement = image_placement_registry.list(buf)[1]
    expect.truthy(placement, 'placed')
    expect.equal(placement.col, 2, 'starts at its wrapper')
    expect.equal(placement.col_offset, 15, 'centered')
  end)

  spec.it('adds no icon over a picture inside a link', function()
    local buf = render { '<a href="x"><img src="a.png"></a><br>' }
    expect.equal(#image_placement_registry.list(buf), 1, 'placed')
    expect.equal(
      #extmark_reader.find_all(buf, extmark_predicates.is_inline),
      0,
      'inline texts'
    )
  end)

  spec.it('keeps the label beside text, a comment or an image', function()
    for _, line in ipairs {
      '<p>text <img src="a.png"></p>',
      '<p><img src="a.png"><!-- note --></p>',
      '<p><img src="a.png"><img src="b.png"></p>',
    } do
      render { line }
      expect.deep_equal(drawn_paths(), {}, line)
    end
  end)

  spec.it('uses the height only without a width', function()
    render {
      '<div>',
      '<img src="a.png" height="40">',
      '<img src="b.png" height="40" width="100">',
      '</div>',
    }
    expect.equal(requests[1].height_pixels, 40, 'height alone')
    expect.is_nil(requests[2].height_pixels, 'height beside a width')
  end)
end)
