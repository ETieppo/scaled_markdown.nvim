local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local fake_pictures = require 'helpers.fake_pictures'
local image_service = require 'scaled_markdown.core.image.image_service'
local inlaid_picture_registry =
  require 'scaled_markdown.core.render.inlaid_picture_registry'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local ART = fake_pictures.ART
---@type string[]
local ART_LINES = { 'one       ', 'two       ', 'three     ', 'four      ' }
local MOD_NAME = 'image'

---@param art ImageArtProps|false|nil
local function answer_with(art)
  stub.replace(image_service, 'last_drawn', function() return nil end)
  stub.replace(image_service, 'request', function() return art end)
end

spec.describe('image_block on a placeholder terminal', function()
  spec.before_each(function()
    fake_pictures.install()
    answer_with(
      vim.tbl_extend(
        'force',
        ART,
        { lines = ART_LINES, highlight = 'PictureId' }
      )
    )
  end)

  spec.it('writes the picture over its source and below it', function()
    local buf = plugin_session.render_only(MOD_NAME, { '![cat](cat.png)', '' })
    local details =
      extmark_reader.find(buf, extmark_predicates.overlay_on_row(0)).details
    expect.equal(
      vim.trim(extmark_reader.virt_text_string(details)),
      'one',
      'first row'
    )
    expect.deep_equal(
      vim.tbl_map(extmark_reader.virt_line_string, details.virt_lines),
      vim.list_slice(ART_LINES, 2),
      'the others'
    )
  end)

  spec.it(
    'claims an image drawn or being prepared, not a failed one',
    function()
      for name, case in pairs {
        drawn = { art = ART, is_claimed = true },
        prepared = { is_claimed = true },
        failed = { art = false, is_claimed = false },
      } do
        answer_with(case.art)
        local buf =
          plugin_session.render_only(MOD_NAME, { '![cat](cat.png)', '' })
        expect.equal(
          inlaid_picture_registry.includes(buf, 0, 0),
          case.is_claimed,
          name
        )
      end
    end
  )
end)
