local expect = require 'harness.assertions'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local spec = require 'harness.spec'

local MOD_NAME = 'checkbox'
---@type string[]
local LINES = { '- [ ] todo', '- [x] done' }

---@param mod_config table<string, any>
---@return (string|false)[]
local function rendered_icons(mod_config)
  local buf = plugin_session.render_only(MOD_NAME, LINES, mod_config)
  ---@type (string|false)[]
  local icons = {}
  for row = 0, #LINES - 1 do
    local marker = extmark_reader.on_row(buf, row)[1]
    icons[row + 1] = marker and marker.details.conceal or false
  end
  return icons
end

spec.describe('checkbox config', function()
  spec.it(
    'applies a global icon to both states',
    function()
      expect.deep_equal(rendered_icons { icon = '*' }, { '*', '*' }, 'global')
    end
  )

  spec.it(
    'lets a state override the global icon',
    function()
      expect.deep_equal(
        rendered_icons { icon = '*', checked = { icon = 'v' } },
        { '*', 'v' },
        'checked icon'
      )
    end
  )

  spec.it(
    'skips a disabled state',
    function()
      expect.deep_equal(
        rendered_icons { unchecked = { enabled = false } },
        { false, '■' },
        'unchecked untouched'
      )
    end
  )

  spec.it('maps the legacy icon keys onto the states', function()
    expect.deep_equal(
      rendered_icons { unchecked_icon = 'o', checked_icon = 'x' },
      { 'o', 'x' },
      'legacy icons'
    )
    local mod_config = plugin_session.mod_config(MOD_NAME) --[[@as CheckboxConfigProps]]
    expect.is_nil(mod_config.checked_icon, 'legacy key removed')
  end)
end)
