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

local QUOTE_BAR = '▎'
---@type string[]
local MODS = { 'image', 'link', 'list', 'quote', 'html_tag', 'html_block' }
---@type ImageArtProps
local ART = {
  positioned_image_id = 7,
  columns = 10,
  rows = 4,
  byte_count = 0,
  width = 100,
  height = 80,
}

---@param lines string[]
---@return integer
local function render(lines)
  plugin_session.start_with_mods(MODS, { quote = { bar = QUOTE_BAR } })
  local buf = buffer_factory.from_lines(lines)
  plugin_session.render(buf)
  return buf
end

---@param details vim.api.keyset.set_extmark
---@return boolean
local function is_cover(details)
  return details.virt_lines ~= nil and details.virt_text_pos == 'overlay'
end

---@param buf integer
---@param col integer
local function expect_picture_at(buf, col)
  local placements = image_placement_registry.list(buf)
  expect.equal(#placements, 1, 'placements')
  expect.equal(placements[1].col, col, 'picture column')
  expect.equal(extmark_reader.find(buf, is_cover).col, col, 'marker kept')
end

spec.describe('pictures in blocks', function()
  spec.before_each(function()
    stub.replace(image_service, 'is_available', function() return true end)
    stub.replace(image_service, 'request', function() return ART end)
    stub.replace(
      image_source,
      'resolve',
      ---@param src string
      function(_, src) return { path = src, reader = 'png', version = '0' } end
    )
  end)

  ---@type table<string, integer>
  local column_by_line = {
    ['- ![a](a.png)'] = 2,
    ['1. ![a](a.png)'] = 3,
    ['- [ ] ![a](a.png)'] = 6,
    ['> ![a](a.png)'] = 2,
    ['> - ![a](a.png)'] = 4,
    ['- [![a](a.png)](https://x.y)'] = 2,
    ['- <img src="a.png">'] = 2,
    ['> <img src="a.png">'] = 2,
    ['- <a href="x"><img src="a.png"></a>'] = 2,
  }
  for line, column in vim.spairs(column_by_line) do
    spec.it(
      'draws ' .. line,
      function() expect_picture_at(render { line, '' }, column) end
    )
  end

  spec.it('carries the bar of a quote down the picture', function()
    local buf = render { '> text', '>', '> ![a](a.png)', '' }
    local lines = extmark_reader.find(buf, is_cover).details.virt_lines or {}
    expect.equal(#lines, ART.rows - 1, 'extra rows')
    for _, line in ipairs(lines) do
      expect.truthy(
        extmark_reader.virt_line_string(line):find(QUOTE_BAR, 1, true),
        'bar'
      )
    end
  end)

  spec.it('draws a linked picture without the link icon', function()
    local buf = render { '[![a](a.png)](https://x.y)', '' }
    expect.equal(#image_placement_registry.list(buf), 1, 'placements')
    expect.equal(
      #extmark_reader.find_all(buf, extmark_predicates.is_inline),
      0,
      'inline texts'
    )
  end)

  spec.it('keeps the link icon of an image beside text', function()
    local buf = render { 'see [![a](a.png)](https://x.y)', '' }
    expect.equal(#image_placement_registry.list(buf), 0, 'placements')
    expect.equal(
      #extmark_reader.find_all(buf, extmark_predicates.is_inline),
      2,
      'link and image icons'
    )
  end)
end)
