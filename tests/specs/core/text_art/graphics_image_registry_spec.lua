local expect = require 'harness.assertions'
local graphics_image_registry =
  require 'scaled_markdown.core.text_art.graphics_image_registry'
local kitty_graphics_protocol =
  require 'scaled_markdown.core.terminal.kitty_graphics_protocol'
local spec = require 'harness.spec'
local stub = require 'harness.stub'

local PAYLOAD = 'sixel payload'
local COLUMNS = 4
local ROWS = 2

spec.describe('graphics_image_registry', function()
  ---@type integer[]
  local deleted_ids = {}

  spec.before_each(function()
    deleted_ids = {}
    stub.replace(
      kitty_graphics_protocol,
      'delete_image',
      ---@param image_id integer
      function(image_id) deleted_ids[#deleted_ids + 1] = image_id end
    )
    graphics_image_registry.release_all()
    deleted_ids = {}
  end)

  spec.it(
    'deletes the released kitty image and clears its highlight',
    function()
      local image_id, highlight_group = graphics_image_registry.allocate()
      graphics_image_registry.release {
        lines = {},
        highlight = highlight_group,
        transmitted_image_id = image_id,
      }
      expect.deep_equal(deleted_ids, { image_id }, 'deleted')
      expect.deep_equal(
        vim.api.nvim_get_hl(0, { name = highlight_group }),
        {},
        'highlight cleared'
      )
    end
  )

  spec.it('forgets a released sixel payload', function()
    local image_id =
      graphics_image_registry.register_positioned(PAYLOAD, COLUMNS, ROWS)
    graphics_image_registry.release {
      lines = {},
      positioned_image_id = image_id,
    }
    expect.is_nil(graphics_image_registry.positioned(image_id), 'forgotten')
  end)

  spec.it('ignores failed, missing and image-less art', function()
    graphics_image_registry.release(false)
    graphics_image_registry.release(nil)
    graphics_image_registry.release { lines = {} }
    expect.equal(#deleted_ids, 0, 'nothing deleted')
  end)

  spec.it('does not delete a released image again on release_all', function()
    local released_id = graphics_image_registry.allocate()
    local kept_id = graphics_image_registry.allocate()
    graphics_image_registry.release {
      lines = {},
      transmitted_image_id = released_id,
    }
    graphics_image_registry.release_all()
    expect.deep_equal(deleted_ids, { released_id, kept_id }, 'each once')
  end)
end)
