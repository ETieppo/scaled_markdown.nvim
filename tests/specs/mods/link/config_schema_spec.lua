local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'link'
---@type string[]
local LINES = { '[a](b)', '', '<https://example.com>' }

---@param mod_config table<string, any>
---@return (string|false)[]
local function rendered_icons(mod_config)
  local buf = plugin_session.render_only(MOD_NAME, LINES, mod_config)
  ---@type (string|false)[]
  local icons = {}
  for index, row in ipairs { 0, 2 } do
    local icon = extmark_reader.find(buf, extmark_predicates.inline_on_row(row))
    icons[index] = icon and icon.details.virt_text[1][1] or false
  end
  return icons
end

spec.describe('link config', function()
  spec.it(
    'keeps the autolink icon by default',
    function()
      expect.deep_equal(rendered_icons {}, { '🔗', '⌁ ' }, 'defaults')
    end
  )

  spec.it(
    'applies a user global icon to autolinks too',
    function()
      expect.deep_equal(rendered_icons { icon = '@' }, { '@', '@' }, 'global')
    end
  )

  spec.it(
    'lets autolinks override the global icon',
    function()
      expect.deep_equal(
        rendered_icons { icon = '@', autolink = { icon = '<>' } },
        { '@', '<>' },
        'autolink icon'
      )
    end
  )

  spec.it(
    'skips disabled autolinks',
    function()
      expect.deep_equal(
        rendered_icons { autolink = { enabled = false } },
        { '🔗', false },
        'autolink untouched'
      )
    end
  )

  spec.it(
    'maps the legacy autolink icon',
    function()
      expect.deep_equal(
        rendered_icons { autolink_icon = 'A' },
        { '🔗', 'A' },
        'legacy icon'
      )
    end
  )
end)
