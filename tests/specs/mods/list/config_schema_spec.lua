local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'list'
---@type string[]
local NESTED_LINES = { '- a', '  - b', '    - c', '      - d', '        - e' }

---@param mod_config table<string, any>
---@return string[]
local function rendered_bullets(mod_config)
  local buf = plugin_session.render_only(MOD_NAME, NESTED_LINES, mod_config)
  ---@type string[]
  local icons = {}
  for row = 0, #NESTED_LINES - 1 do
    local bullet =
      extmark_reader.find(buf, extmark_predicates.overlay_on_row(row))
    icons[row + 1] = bullet and bullet.details.virt_text[1][1] or ''
  end
  return icons
end

spec.describe('list config', function()
  spec.it(
    'applies a global icon to every level',
    function()
      expect.deep_equal(
        rendered_bullets { icon = '-' },
        { '-', '-', '-', '-', '-' },
        'global icon'
      )
    end
  )

  spec.it(
    'lets a level override the global icon',
    function()
      expect.deep_equal(
        rendered_bullets { icon = '-', l2 = { icon = '+' } },
        { '-', '+', '-', '-', '-' },
        'level icon'
      )
    end
  )

  spec.it(
    'cycles through extra levels the user adds',
    function()
      expect.deep_equal(
        rendered_bullets { l5 = { icon = '5' } },
        { '●', '○', '◆', '◇', '5' },
        'fifth level'
      )
    end
  )

  spec.it(
    'skips disabled levels',
    function()
      expect.deep_equal(
        rendered_bullets { l2 = { enabled = false } },
        { '●', '', '◆', '◇', '●' },
        'l2 untouched'
      )
    end
  )

  spec.it('maps the legacy bullets list onto the levels', function()
    expect.deep_equal(
      rendered_bullets { bullets = { 'a', 'b' } },
      { 'a', 'b', 'a', 'b', 'a' },
      'legacy cycle'
    )
    local mod_config = plugin_session.mod_config(MOD_NAME) --[[@as ListConfigProps]]
    expect.is_nil(mod_config.bullets, 'legacy key removed')
  end)
end)
