local expect = require 'harness.assertions'
local extmark_predicates = require 'helpers.extmark_predicates'
local extmark_reader = require 'helpers.extmark_reader'
local plugin_session = require 'helpers.plugin_session'
local level_config = require 'scaled_markdown.mods.list.level_config'
local spec = require 'harness.spec'

local MOD_NAME = 'list'
local BULLET_GROUP = 'ScaledMarkdownListBullet'
local ORDERED_GROUP = 'ScaledMarkdownListOrdered'
local INDENTED_BULLET_COLUMN = 2
local CUSTOM_BULLET = '>'
---@type integer[]
local BULLET_ROWS = { 0, 2, 4 }
---@type string[]
local NESTED_LINES = {
  '- level one',
  '  - level two',
  '    - level three',
  '      - level four',
  '        - level five',
}

---@param buf integer
---@param row integer
---@return ExtmarkEntryProps
local function bullet_on_row(buf, row)
  return extmark_reader.find(buf, extmark_predicates.overlay_on_row(row))
end

---@return string[]
local function bullets()
  local mod_config = plugin_session.mod_config(MOD_NAME) --[[@as ListConfigProps]]
  ---@type string[]
  local level_icons = {}
  for level = 1, level_config.DEFAULT_LEVEL_COUNT do
    level_icons[level] = mod_config[level_config.key(level)].icon
  end
  return level_icons
end

spec.describe('list render', function()
  spec.it('overlays the bullet character at its column', function()
    local bullet =
      bullet_on_row(plugin_session.render_only(MOD_NAME, { '  - indented' }), 0)
    expect.equal(bullet.col, INDENTED_BULLET_COLUMN, 'bullet column')
    expect.deep_equal(
      bullet.details.virt_text,
      { { bullets()[1], BULLET_GROUP } },
      'bullet chunk'
    )
  end)

  spec.it('cycles bullets by nesting depth', function()
    local buf = plugin_session.render_only(MOD_NAME, NESTED_LINES)
    local configured_bullets = bullets()
    for row = 0, #NESTED_LINES - 1 do
      expect.equal(
        bullet_on_row(buf, row).details.virt_text[1][1],
        configured_bullets[row % #configured_bullets + 1],
        ('depth %d bullet'):format(row + 1)
      )
    end
  end)

  spec.it('replaces minus, plus and star markers', function()
    local buf =
      plugin_session.render_only(MOD_NAME, { '- a', '', '+ b', '', '* c' })
    for _, row in ipairs(BULLET_ROWS) do
      expect.truthy(bullet_on_row(buf, row), ('bullet on row %d'):format(row))
    end
  end)

  spec.it('highlights ordered markers without replacing them', function()
    local buf = plugin_session.render_only(MOD_NAME, { '1. one', '2) two' })
    local ordered = extmark_reader.find_all(
      buf,
      extmark_predicates.with_highlight(ORDERED_GROUP)
    )
    expect.equal(#ordered, 2, 'two ordered markers')
    expect.is_nil(bullet_on_row(buf, 0), 'no overlay for ordered')
  end)

  spec.it('uses the configured bullets', function()
    local buf = plugin_session.render_only(
      MOD_NAME,
      { '- a', '  - b' },
      { bullets = { CUSTOM_BULLET } }
    )
    expect.equal(
      bullet_on_row(buf, 0).details.virt_text[1][1],
      CUSTOM_BULLET,
      '1'
    )
    expect.equal(
      bullet_on_row(buf, 1).details.virt_text[1][1],
      CUSTOM_BULLET,
      '2'
    )
  end)
end)
