local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local fake_pictures = require 'helpers.fake_pictures'
local graphics_placeholder_builder =
  require 'scaled_markdown.core.text_art.graphics_placeholder_builder'
local image_service = require 'scaled_markdown.core.image.image_service'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local HIGHLIGHT = 'PictureId'
local PICTURE_ROW = 2
local IMAGE_COL = 2
local ART = fake_pictures.ART
---@type string[]
local LINES = {
  '| Picture | Name |',
  '| ------- | ---- |',
  '| ![a](a.png) | text |',
  '| b | c |',
  '',
}

---@param line [string, string|string[]][]
---@return [string, string|string[]][]
local function picture_chunks(line)
  return vim.tbl_filter(
    ---@param chunk [string, string|string[]]
    ---@return boolean
    function(chunk) return graphics_placeholder_builder.is_placeholder(chunk[1]) end,
    line
  )
end

spec.describe('table pictures on a placeholder terminal', function()
  ---@type string[]
  local art_lines = {}

  spec.before_each(function()
    fake_pictures.install()
    art_lines = graphics_placeholder_builder.build_lines(ART.columns, ART.rows)
    stub.replace(
      image_service,
      'request',
      function()
        return vim.tbl_extend(
          'force',
          ART,
          { lines = art_lines, highlight = HIGHLIGHT }
        )
      end
    )
  end)

  ---@param buf integer
  ---@return [string, string|string[]][][]
  local function picture_lines(buf)
    local overlay =
      extmark_reader.find(buf, extmark_predicates.overlay_on_row(PICTURE_ROW))
    local below = extmark_reader.find(
      buf,
      function(details, entry)
        return entry.row == PICTURE_ROW
          and extmark_predicates.virt_lines_below(details)
      end
    )
    local lines = { overlay.details.virt_text }
    return vim.list_extend(lines, below.details.virt_lines)
  end

  spec.it('writes each row of the picture on its own line', function()
    local lines = picture_lines(plugin_session.render_only('table', LINES))
    for row_index, art_line in ipairs(art_lines) do
      expect.deep_equal(
        picture_chunks(lines[row_index]),
        { { art_line, HIGHLIGHT } },
        'row ' .. row_index
      )
    end
  end)

  spec.it('keeps row decorations off the picture', function()
    local buf = plugin_session.render_only('table', LINES, {
      row_stripe = { enabled = true, fg = '#ffff00', bg = '#333355' },
      row_underline = { enabled = true, fg = '#ff0000' },
    })
    for _, line in ipairs(picture_lines(buf)) do
      for _, chunk in ipairs(picture_chunks(line)) do
        expect.equal(chunk[2], HIGHLIGHT, 'highlight carries the picture id')
      end
    end
  end)

  spec.it('tells other plugins the table draws its images', function()
    local buf = plugin_session.render_only('table', LINES)
    expect.truthy(
      inlaid_picture_registry.includes(buf, PICTURE_ROW, IMAGE_COL),
      'claimed'
    )
    stub.replace(image_service, 'is_available', function() return false end)
    plugin_session.render(buf)
    expect.falsy(
      inlaid_picture_registry.includes(buf, PICTURE_ROW, IMAGE_COL),
      'left to others'
    )
  end)
end)
